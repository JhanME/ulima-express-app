import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/presentation/view_state.dart';
import '../domain/models/delivery_models.dart';
import '../domain/repositories/delivery_repository.dart';

class DeliveryTrackingViewModel extends ChangeNotifier {
  DeliveryTrackingViewModel(this._repository, {this.onSessionInvalid});

  final DeliveryRepository _repository;
  final Future<void> Function(int statusCode)? onSessionInvalid;

  ViewState state = ViewState.initial;
  Delivery? delivery;
  DeliveryTracking? tracking;
  String? errorMessage;
  String? successMessage;
  bool isProcessing = false;
  bool abandoned = false;
  bool _disposed = false;

  Future<void> attach(Delivery value) async {
    delivery = value;
    abandoned = false;
    await loadTracking();
  }

  Future<void> loadTracking() async {
    final current = delivery;
    if (current == null) return;
    state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      tracking = await _repository.getTracking(current.id);
      state = ViewState.success;
    } on ApiException catch (error) {
      if (await _handleSessionError(error)) return;
      state = ViewState.error;
      errorMessage = _errorMessage(error, 'cargar el seguimiento');
    } on Object {
      state = ViewState.error;
      errorMessage = 'No pudimos cargar el seguimiento.';
    }
    notifyListeners();
  }

  Future<bool> markPickedUp() => _updateDelivery(
    () => _repository.markPickedUp(delivery!.id),
    success: 'Recojo confirmado.',
  );

  Future<bool> startTrip() => _updateDelivery(
    () => _repository.startTrip(delivery!.id),
    success: 'Traslado iniciado.',
  );

  Future<bool> confirmOtp(String otp) async {
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      errorMessage = 'Ingresa un código de 6 dígitos.';
      notifyListeners();
      return false;
    }
    return _updateDelivery(
      () => _repository.confirmDelivery(delivery!.id, otp),
      success: 'Entrega confirmada correctamente.',
    );
  }

  Future<bool> abandon({
    required AbandonmentReason reason,
    String? notes,
  }) async {
    if (delivery == null || isProcessing) return false;
    isProcessing = true;
    errorMessage = null;
    successMessage = null;
    notifyListeners();
    try {
      final result = await _repository.abandonDelivery(
        deliveryId: delivery!.id,
        reason: reason,
        notes: notes,
      );
      abandoned = result.accepted;
      successMessage = result.message;
      return result.accepted;
    } on ApiException catch (error) {
      if (await _handleSessionError(error)) return false;
      errorMessage = _errorMessage(error, 'registrar el abandono');
      return false;
    } on Object {
      errorMessage = 'No pudimos registrar el abandono.';
      return false;
    } finally {
      isProcessing = false;
      notifyListeners();
    }
  }

  Future<bool> reportIncident({
    required IncidentType type,
    required String description,
  }) async {
    if (delivery == null || isProcessing) return false;
    if (description.trim().length < 5) {
      errorMessage = 'Describe la incidencia con al menos 5 caracteres.';
      notifyListeners();
      return false;
    }
    isProcessing = true;
    errorMessage = null;
    successMessage = null;
    notifyListeners();
    try {
      final result = await _repository.reportIncident(
        deliveryId: delivery!.id,
        type: type,
        description: description,
      );
      delivery = delivery!.copyWith(status: result.deliveryStatus);
      successMessage = 'Incidencia registrada. La entrega quedó suspendida.';
      return true;
    } on ApiException catch (error) {
      if (await _handleSessionError(error)) return false;
      errorMessage = _errorMessage(error, 'registrar la incidencia');
      return false;
    } on Object {
      errorMessage = 'No pudimos registrar la incidencia.';
      return false;
    } finally {
      isProcessing = false;
      notifyListeners();
    }
  }

  Future<bool> _updateDelivery(
    Future<Delivery> Function() operation, {
    required String success,
  }) async {
    if (delivery == null || isProcessing) return false;
    isProcessing = true;
    errorMessage = null;
    successMessage = null;
    notifyListeners();
    try {
      delivery = await operation();
      state = ViewState.success;
      successMessage = success;
      return true;
    } on ApiException catch (error) {
      if (await _handleSessionError(error)) return false;
      errorMessage = _errorMessage(error, 'actualizar la entrega');
      return false;
    } on Object {
      errorMessage = 'No pudimos actualizar la entrega.';
      return false;
    } finally {
      isProcessing = false;
      notifyListeners();
    }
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
    if (error.code == 'TIMEOUT') {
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
