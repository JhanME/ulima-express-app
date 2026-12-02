import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/presentation/view_state.dart';
import '../domain/models/courier_profile.dart';
import '../domain/repositories/courier_repository.dart';

class CourierHomeViewModel extends ChangeNotifier {
  CourierHomeViewModel(this._repository, {this.onSessionInvalid});
  final CourierRepository _repository;
  final Future<void> Function(int statusCode)? onSessionInvalid;

  ViewState state = ViewState.initial;
  CourierProfile? profile;
  String? errorMessage;
  bool isUpdatingAvailability = false;

  Future<void> load() async {
    state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      profile = await _repository.getProfile();
      state = ViewState.success;
    } on ApiException catch (error) {
      if (await _invalidateSession(error)) return;
      state = ViewState.error;
      errorMessage = error.message;
    } on Object {
      state = ViewState.error;
      errorMessage = 'No pudimos cargar tu perfil de repartidor.';
    }
    notifyListeners();
  }

  Future<void> setAvailable(bool value) async {
    final current = profile;
    if (current == null || isUpdatingAvailability) return;
    isUpdatingAvailability = true;
    errorMessage = null;
    notifyListeners();
    var sessionInvalidated = false;
    try {
      profile = await _repository.updateAvailability(
        currentProfile: current,
        availability: value
            ? AvailabilityStatus.available
            : AvailabilityStatus.unavailable,
        locationConsent: value,
      );
      state = ViewState.success;
    } on ApiException catch (error) {
      sessionInvalidated = await _invalidateSession(error);
      if (sessionInvalidated) return;
      errorMessage = error.statusCode == 409
          ? 'Ya tienes una entrega activa y no puedes cambiar este estado.'
          : error.message;
    } on Object {
      errorMessage = 'No pudimos actualizar tu disponibilidad.';
    } finally {
      isUpdatingAvailability = false;
      if (!sessionInvalidated) notifyListeners();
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
}
