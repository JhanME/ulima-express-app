import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/presentation/view_state.dart';
import '../domain/models/delivery_models.dart';
import '../domain/repositories/delivery_repository.dart';

Future<void> _wait(Duration duration) => Future<void>.delayed(duration);

/// Result of reading the delivery after a write whose outcome is unknown.
/// [delivery] is null when the courier can no longer see it (403/404), which
/// after an abandonment means it was applied.
typedef _Confirmation = ({Delivery? delivery});

class DeliveryTrackingViewModel extends ChangeNotifier {
  DeliveryTrackingViewModel(
    this._repository, {
    this.onSessionInvalid,
    this.writeRetryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 3),
      Duration(seconds: 4),
    ],
    Future<void> Function(Duration) delay = _wait,
  }) // A public name keeps the constructor readable.
    // ignore: prefer_initializing_formals
    : _delay = delay;

  final DeliveryRepository _repository;
  final Future<void> Function(int statusCode)? onSessionInvalid;

  /// Pauses before resending a write that a status check showed was not
  /// applied. They cover the few seconds a failover takes.
  final List<Duration> writeRetryDelays;
  final Future<void> Function(Duration) _delay;

  ViewState state = ViewState.initial;
  Delivery? delivery;
  DeliveryTracking? tracking;
  String? errorMessage;
  String? successMessage;
  bool isProcessing = false;
  bool abandoned = false;
  bool _needsStatusCheck = false;
  bool _isReconnecting = false;
  bool _disposed = false;

  /// The last write ended with an unknown outcome and the delivery could not
  /// be read back. Writes stay blocked until a status check succeeds.
  bool get needsStatusCheck => _needsStatusCheck;
  bool get isReconnecting => _isReconnecting;
  bool get canAct => !isProcessing && !needsStatusCheck;
  bool get canStartTrip =>
      delivery?.status == DeliveryStatus.pickedUp &&
      !isProcessing &&
      !needsStatusCheck;

  Future<void> attach(Delivery value) async {
    if (delivery?.id != value.id) {
      delivery = value;
      tracking = null;
      abandoned = false;
      _needsStatusCheck = false;
    }
    await loadTracking();
  }

  Future<void> loadTracking() async {
    if (needsStatusCheck) {
      await retryStatusCheck();
      return;
    }
    final current = delivery;
    if (current == null) return;
    state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await _repository.getTracking(current.id);
      if (!_isAttached(current.id)) return;
      tracking = result;
      state = ViewState.success;
    } on ApiException catch (error) {
      if (await _handleSessionError(error)) return;
      if (error.isTransient && tracking != null) {
        // Keep the last confirmed tracking while the service reconnects.
        state = ViewState.success;
      } else {
        // The previous history (if any) stays visible with the error.
        state = tracking != null ? ViewState.success : ViewState.error;
        errorMessage = _errorMessage(error, 'cargar el seguimiento');
      }
    } on Object {
      state = tracking != null ? ViewState.success : ViewState.error;
      errorMessage = 'No pudimos cargar el seguimiento.';
    }
    notifyListeners();
  }

  /// Background refresh of the tracking used by the screen's periodic check.
  /// Returns the instance that answered, for display only.
  Future<String?> checkServiceInstance(String deliveryId) async {
    final result = await _repository.getTracking(deliveryId);
    if (_isAttached(deliveryId)) {
      tracking = result;
      notifyListeners();
    }
    return result.serviceInstance;
  }

  Future<bool> markPickedUp() => _write(
    action: 'confirmar el recojo',
    success: 'Recojo confirmado.',
    send: _repository.markPickedUp,
    applied: (confirmed) =>
        confirmed != null &&
        _reached(confirmed.status, DeliveryStatus.pickedUp),
  );

  Future<bool> startTrip() async {
    if (!canStartTrip) return false;
    return _write(
      action: 'iniciar el traslado',
      success: 'Traslado iniciado.',
      send: _repository.startTrip,
      applied: (confirmed) =>
          confirmed != null &&
          _reached(confirmed.status, DeliveryStatus.inTransit),
    );
  }

  Future<bool> confirmOtp(String otp) async {
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      errorMessage = 'Ingresa un código de 6 dígitos.';
      notifyListeners();
      return false;
    }
    return _write(
      action: 'confirmar la entrega',
      success: 'Entrega confirmada correctamente.',
      send: (id) => _repository.confirmDelivery(id, otp),
      applied: (confirmed) => confirmed?.status == DeliveryStatus.delivered,
    );
  }

  Future<bool> abandon({
    required AbandonmentReason reason,
    String? notes,
  }) async {
    final courierId = delivery?.courierId;
    final done = await _write<DeliveryActionResult>(
      action: 'registrar el abandono',
      success: 'La entrega volverá a buscar repartidor.',
      send: (id) => _repository.abandonDelivery(
        deliveryId: id,
        reason: reason,
        notes: notes,
      ),
      onSent: (result) {
        abandoned = result.accepted;
        successMessage = result.message;
      },
      // After an abandonment the courier no longer sees the delivery, or it
      // is assigned to someone else or back to searching.
      goneMeansApplied: true,
      // The courier no longer sees the delivery after abandoning it.
      refreshHistory: false,
      applied: (confirmed) =>
          confirmed == null ||
          confirmed.courierId != courierId ||
          confirmed.status != DeliveryStatus.assigned,
      onApplied: (_) => abandoned = true,
    );
    return done && abandoned;
  }

  Future<bool> reportIncident({
    required IncidentType type,
    required String description,
  }) async {
    if (delivery == null || isProcessing || needsStatusCheck) return false;
    if (description.trim().length < 5) {
      errorMessage = 'Describe la incidencia con al menos 5 caracteres.';
      notifyListeners();
      return false;
    }
    return _write<IncidentResult>(
      action: 'registrar la incidencia',
      success: 'Incidencia registrada. La entrega quedó suspendida.',
      send: (id) => _repository.reportIncident(
        deliveryId: id,
        type: type,
        description: description,
      ),
      onSent: (result) {
        delivery = delivery!.copyWith(status: result.deliveryStatus);
      },
      applied: (confirmed) => confirmed?.status == DeliveryStatus.incident,
    );
  }

  /// Reads the delivery again after a status check failed.
  Future<void> retryStatusCheck() async {
    final current = delivery;
    if (current == null || !needsStatusCheck || isProcessing) return;
    _beginUpdate();
    try {
      final check = await _confirm(current.id, goneMeansApplied: false);
      if (check?.delivery case final confirmed?) {
        _applyDeliveryUpdate(confirmed, success: null);
      }
    } finally {
      isProcessing = false;
      notifyListeners();
    }
  }

  /// Runs a write with failover recovery and then reads the history again,
  /// so the event the backend stored (with its actor and server time) shows
  /// up even when the change was confirmed by the ESC-18 status check.
  Future<bool> _write<T>({
    required String action,
    required String success,
    required Future<T> Function(String deliveryId) send,
    required bool Function(Delivery? confirmed) applied,
    void Function(T value)? onSent,
    void Function(Delivery? confirmed)? onApplied,
    bool goneMeansApplied = false,
    bool refreshHistory = true,
  }) async {
    final deliveryId = delivery?.id;
    final before = delivery?.status;
    final done = await _sendWithRecovery<T>(
      action: action,
      success: success,
      send: send,
      applied: applied,
      onSent: onSent,
      onApplied: onApplied,
      goneMeansApplied: goneMeansApplied,
    );
    if (refreshHistory &&
        deliveryId != null &&
        _isAttached(deliveryId) &&
        (done || delivery?.status != before)) {
      await _refreshHistory(deliveryId);
    }
    return done;
  }

  /// Reads the tracking without a loading state. On failure the previous
  /// history stays; the periodic check will bring the new event.
  Future<void> _refreshHistory(String deliveryId) async {
    try {
      final result = await _repository.getTracking(deliveryId);
      if (!_isAttached(deliveryId)) return;
      tracking = result;
      notifyListeners();
    } on Object {
      // Keep the history already on screen.
    }
  }

  /// Sends a delivery write once and recovers from a failover without ever
  /// resending it blindly. After a gateway error or a timeout the outcome is
  /// unknown, so the delivery is read back first: if the write took effect
  /// it is reported as done, and it is resent only if the state did not move.
  /// A 409 INVALID_DELIVERY_TRANSITION means it was already applied: the
  /// real state is shown without an error.
  Future<bool> _sendWithRecovery<T>({
    required String action,
    required String success,
    required Future<T> Function(String deliveryId) send,
    required bool Function(Delivery? confirmed) applied,
    void Function(T value)? onSent,
    void Function(Delivery? confirmed)? onApplied,
    bool goneMeansApplied = false,
  }) async {
    final current = delivery;
    if (current == null || isProcessing || needsStatusCheck) return false;
    final deliveryId = current.id;
    final before = current.status;
    _beginUpdate();
    try {
      for (var attempt = 0; ; attempt++) {
        try {
          final value = await send(deliveryId);
          if (!_isAttached(deliveryId)) return false;
          if (onSent != null) {
            onSent(value);
          } else {
            delivery = value as Delivery;
          }
          successMessage ??= success;
          state = ViewState.success;
          return true;
        } on ApiException catch (error) {
          if (!_isAttached(deliveryId)) return false;
          if (!error.isTransient && !error.isInvalidTransition) {
            if (await _handleSessionError(error)) return false;
            errorMessage = _errorMessage(error, action);
            return false;
          }
          final check = await _confirm(
            deliveryId,
            goneMeansApplied: goneMeansApplied,
          );
          if (check == null || !_isAttached(deliveryId)) return false;
          final confirmed = check.delivery;
          if (applied(confirmed)) {
            if (confirmed != null) delivery = confirmed;
            onApplied?.call(confirmed);
            successMessage = success;
            state = ViewState.success;
            return true;
          }
          _applyDeliveryUpdate(confirmed!, success: null);
          // A 409 or a state that moved elsewhere: show the real state.
          if (error.isInvalidTransition || confirmed.status != before) {
            return false;
          }
          if (attempt >= writeRetryDelays.length) {
            errorMessage =
                'El servicio sigue reconectándose. Intenta nuevamente en unos '
                'segundos.';
            return false;
          }
          _isReconnecting = true;
          notifyListeners();
          await _delay(writeRetryDelays[attempt]);
          if (!_isAttached(deliveryId)) return false;
        }
      }
    } on Object {
      if (_isAttached(deliveryId)) errorMessage = 'No pudimos $action.';
      return false;
    } finally {
      isProcessing = false;
      _isReconnecting = false;
      notifyListeners();
    }
  }

  Future<_Confirmation?> _confirm(
    String deliveryId, {
    required bool goneMeansApplied,
  }) async {
    _needsStatusCheck = true;
    _isReconnecting = true;
    notifyListeners();
    try {
      // GET is retried by ApiClient during the failover window.
      final confirmed = await _repository.getDelivery(deliveryId);
      _needsStatusCheck = false;
      return (delivery: confirmed);
    } on ApiException catch (error) {
      if (goneMeansApplied &&
          (error.statusCode == 403 || error.statusCode == 404)) {
        _needsStatusCheck = false;
        return (delivery: null);
      }
      if (_isAttached(deliveryId)) await _handleSessionError(error);
      return null;
    } on Object {
      return null;
    } finally {
      _isReconnecting = false;
    }
  }

  static const _progress = [
    DeliveryStatus.assigned,
    DeliveryStatus.pickedUp,
    DeliveryStatus.inTransit,
    DeliveryStatus.delivered,
  ];

  static bool _reached(DeliveryStatus status, DeliveryStatus target) {
    final index = _progress.indexOf(status);
    return index >= 0 && index >= _progress.indexOf(target);
  }

  bool _isAttached(String deliveryId) =>
      !_disposed && delivery?.id == deliveryId;

  void _beginUpdate() {
    isProcessing = true;
    errorMessage = null;
    successMessage = null;
    notifyListeners();
  }

  void _applyDeliveryUpdate(Delivery updated, {required String? success}) {
    delivery = updated;
    state = ViewState.success;
    successMessage = success;
  }

  Future<bool> _handleSessionError(ApiException error) async {
    final status = error.statusCode;
    if ((status != 401 && status != 403) || onSessionInvalid == null) {
      return false;
    }
    await onSessionInvalid!(status!);
    return true;
  }

  String _errorMessage(ApiException error, String action) {
    if (error.code == ApiException.timeoutCode) {
      return 'La solicitud tardó demasiado. Intenta nuevamente.';
    }
    if (error.statusCode == 429) {
      return 'Demasiados intentos. Espera un momento antes de continuar.';
    }
    if (error.statusCode == 500) {
      return 'El servicio tuvo un problema al $action.';
    }
    return error.message;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
