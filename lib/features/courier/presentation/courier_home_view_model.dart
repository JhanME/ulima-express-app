import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/presentation/view_state.dart';
import '../domain/models/courier_profile.dart';
import '../domain/repositories/courier_repository.dart';

class CourierHomeViewModel extends ChangeNotifier {
  CourierHomeViewModel(
    this._repository, {
    this.onSessionInvalid,
    this.reconnectRetry = const Duration(seconds: 3),
  });
  final CourierRepository _repository;
  final Future<void> Function(int statusCode)? onSessionInvalid;

  /// Pause before loading the profile again after a transient failure.
  final Duration reconnectRetry;

  static const _slowAfter = Duration(milliseconds: 1500);

  ViewState state = ViewState.initial;
  CourierProfile? profile;
  String? errorMessage;
  bool isUpdatingAvailability = false;

  /// The courier service is failing over. The screen keeps the last profile
  /// (or the loading state) and retries on its own.
  bool reconnecting = false;
  bool _loading = false;
  bool _disposed = false;
  Timer? _retry;
  Timer? _slowLoad;

  Future<void> load() async {
    if (_disposed || _loading) return;
    _loading = true;
    _retry?.cancel();
    if (profile == null) state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    // GETs are retried by ApiClient during a failover; show it meanwhile.
    _slowLoad = Timer(_slowAfter, () {
      if (_loading && !reconnecting) {
        reconnecting = true;
        notifyListeners();
      }
    });
    try {
      profile = await _repository.getProfile();
      reconnecting = false;
      state = ViewState.success;
    } on ApiException catch (error) {
      if (await _invalidateSession(error)) return;
      if (error.isTransient) {
        reconnecting = true;
        _retry = Timer(reconnectRetry, () => unawaited(load()));
      } else {
        reconnecting = false;
        if (profile == null) state = ViewState.error;
        errorMessage = error.message;
      }
    } on Object {
      reconnecting = false;
      if (profile == null) state = ViewState.error;
      errorMessage = 'No pudimos cargar tu perfil de repartidor.';
    } finally {
      _slowLoad?.cancel();
      _loading = false;
    }
    notifyListeners();
  }

  Future<void> setAvailable(bool value) async {
    final current = profile;
    if (current == null || isUpdatingAvailability) return;
    isUpdatingAvailability = true;
    errorMessage = null;
    notifyListeners();
    final availability = value
        ? AvailabilityStatus.available
        : AvailabilityStatus.unavailable;
    var sessionInvalidated = false;
    try {
      profile = await _repository.updateAvailability(
        currentProfile: current,
        availability: availability,
        locationConsent: value,
      );
      state = ViewState.success;
    } on ApiException catch (error) {
      sessionInvalidated = await _invalidateSession(error);
      if (sessionInvalidated) return;
      if (error.isTransient) {
        // Outcome unknown: read the profile instead of resending the change.
        await _confirmAvailability(availability);
      } else {
        errorMessage = error.statusCode == 409
            ? 'Ya tienes una entrega activa y no puedes cambiar este estado.'
            : error.message;
      }
    } on Object {
      errorMessage = 'No pudimos actualizar tu disponibilidad.';
    } finally {
      isUpdatingAvailability = false;
      if (!sessionInvalidated) notifyListeners();
    }
  }

  Future<void> _confirmAvailability(AvailabilityStatus wanted) async {
    try {
      profile = await _repository.getProfile();
      if (profile?.availability != wanted) {
        errorMessage =
            'El servicio se está reconectando. Intenta nuevamente en unos '
            'segundos.';
      }
    } on Object {
      errorMessage =
          'No pudimos confirmar tu disponibilidad. Intenta nuevamente en unos '
          'segundos.';
    }
  }

  Future<bool> _invalidateSession(ApiException error) async {
    final statusCode = error.statusCode;
    if ((statusCode != 401 && statusCode != 403) || onSessionInvalid == null) {
      return false;
    }
    await onSessionInvalid!(statusCode!);
    return true;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _slowLoad?.cancel();
    super.dispose();
  }
}
