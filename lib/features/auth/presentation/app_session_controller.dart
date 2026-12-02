import 'package:flutter/foundation.dart';

import '../domain/models/auth_session.dart';
import '../domain/repositories/auth_repository.dart';

enum AppSessionState { checking, signedOut, signedIn }

enum AppMode { buying, courier }

class AppSessionController extends ChangeNotifier {
  AppSessionController(this._repository);

  final AuthRepository _repository;
  AppSessionState state = AppSessionState.checking;
  AppMode mode = AppMode.buying;
  AuthSession? session;
  String? notice;
  bool _courierAccessBlocked = false;

  bool get canUseCourier =>
      !_courierAccessBlocked &&
      (session?.user.roles.contains('COURIER') ?? false);

  Future<void> restore() async {
    state = AppSessionState.checking;
    notifyListeners();
    try {
      final restored = await _repository.restoreSession();
      if (restored == null) {
        _setSignedOut();
      } else {
        session = restored;
        mode = AppMode.buying;
        _courierAccessBlocked = false;
        notice = null;
        state = AppSessionState.signedIn;
      }
    } on Object {
      await _repository.clearSession();
      _setSignedOut(
        'No pudimos restaurar tu sesión. Inicia sesión nuevamente.',
      );
    }
    notifyListeners();
  }

  void accept(AuthSession authenticatedSession) {
    session = authenticatedSession;
    mode = AppMode.buying;
    _courierAccessBlocked = false;
    notice = null;
    state = AppSessionState.signedIn;
    notifyListeners();
  }

  void setMode(AppMode nextMode) {
    if (state != AppSessionState.signedIn ||
        (nextMode == AppMode.courier && !canUseCourier)) {
      return;
    }
    mode = nextMode;
    notice = null;
    notifyListeners();
  }

  Future<void> signOut() async {
    await _repository.clearSession();
    _setSignedOut();
    notifyListeners();
  }

  Future<void> invalidate(int statusCode) async {
    if (statusCode == 403) {
      mode = AppMode.buying;
      _courierAccessBlocked = true;
      notice = 'Tu cuenta ya no tiene acceso al modo repartidor.';
      notifyListeners();
      return;
    }
    await _repository.clearSession();
    _setSignedOut('Tu sesión expiró. Inicia sesión nuevamente.');
    notifyListeners();
  }

  void _setSignedOut([String? message]) {
    session = null;
    mode = AppMode.buying;
    _courierAccessBlocked = false;
    notice = message;
    state = AppSessionState.signedOut;
  }
}
