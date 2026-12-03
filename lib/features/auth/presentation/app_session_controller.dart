import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/models/auth_session.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/repositories/mode_preference.dart';

export '../domain/repositories/mode_preference.dart' show AppMode;

enum AppSessionState { checking, signedOut, signedIn }

class AppSessionController extends ChangeNotifier {
  AppSessionController(this._repository, {this.modePreference});

  final AuthRepository _repository;
  final ModePreference? modePreference;
  Future<void> _modeWrite = Future.value();
  AppSessionState state = AppSessionState.checking;
  AppMode mode = AppMode.buying;
  AuthSession? session;
  String? notice;
  bool _courierAccessBlocked = false;

  bool get canUseCourier =>
      !_courierAccessBlocked &&
      session?.user.courierEnabled != false &&
      (session?.user.roles.contains('COURIER') ?? false);

  Future<void> restore() async {
    state = AppSessionState.checking;
    notifyListeners();
    try {
      final restored = await _repository.restoreSession();
      if (restored == null) {
        _setSignedOut();
      } else {
        await _setSignedIn(restored);
      }
    } on Object {
      await _repository.clearSession();
      _setSignedOut(
        'No pudimos restaurar tu sesión. Inicia sesión nuevamente.',
      );
    }
    notifyListeners();
  }

  Future<void> accept(AuthSession authenticatedSession) async {
    state = AppSessionState.checking;
    notifyListeners();
    await _setSignedIn(authenticatedSession);
    notifyListeners();
  }

  Future<void> _setSignedIn(AuthSession authenticatedSession) async {
    AppMode? preferred;
    try {
      await _modeWrite;
      preferred = await modePreference?.read(authenticatedSession.user.id);
    } on Exception {
      // A storage failure should not prevent account access.
    }
    session = authenticatedSession;
    _courierAccessBlocked = false;
    mode = canUseCourier ? preferred ?? AppMode.buying : AppMode.buying;
    notice = null;
    state = AppSessionState.signedIn;
  }

  Future<void> setMode(AppMode nextMode) async {
    if (state != AppSessionState.signedIn ||
        (nextMode == AppMode.courier && !canUseCourier)) {
      return;
    }
    mode = nextMode;
    _rememberMode(nextMode);
    notice = null;
    notifyListeners();
    await _modeWrite;
  }

  Future<void> signOut() async {
    await _repository.logout();
    _setSignedOut();
    notifyListeners();
  }

  Future<void> invalidate(int statusCode) async {
    if (statusCode == 403) {
      mode = AppMode.buying;
      _courierAccessBlocked = true;
      _rememberMode(AppMode.buying);
      notice = 'Tu cuenta ya no tiene acceso al modo repartidor.';
      notifyListeners();
      return;
    }
    await _repository.clearSession();
    _setSignedOut('Tu sesión expiró. Inicia sesión nuevamente.');
    notifyListeners();
  }

  void _rememberMode(AppMode value) {
    final store = modePreference;
    final userId = session?.user.id;
    if (store == null || userId == null) return;
    _modeWrite = _modeWrite.then((_) async {
      try {
        await store.save(userId, value);
      } on Exception {
        // Preserve the selected mode for the current session.
      }
    });
    unawaited(_modeWrite);
  }

  void _setSignedOut([String? message]) {
    session = null;
    mode = AppMode.buying;
    _courierAccessBlocked = false;
    notice = message;
    state = AppSessionState.signedOut;
  }
}
