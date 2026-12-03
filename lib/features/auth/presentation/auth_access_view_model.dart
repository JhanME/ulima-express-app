import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../domain/models/auth_failure.dart';
import '../domain/models/auth_validation.dart';
import '../domain/repositories/auth_repository.dart';
import 'auth_cooldown.dart';

enum AuthScreen { login, register, verify, forgot, reset }

enum _Request { register, verify, resend, forgot, reset }

class AuthAccessViewModel extends ChangeNotifier {
  AuthAccessViewModel(this._repository, {this.now});

  final AuthRepository _repository;
  final DateTime Function()? now;
  late final _cooldown = AuthCooldown(notifyListeners, now: now);
  static const _sendInterval = Duration(seconds: 60);
  static const _forgotNotice =
      'Si la cuenta existe, enviaremos un código a ese correo.';
  static const _resendNotice =
      'Si corresponde, enviaremos un código nuevo. Usa el último código recibido.';

  AuthScreen screen = AuthScreen.login;
  String email = '';
  String? notice;
  AuthFailure? failure;
  bool busy = false;
  int codeRevision = 0;
  bool _disposed = false;

  int get resendSeconds => _cooldown.seconds((_Request.resend, email));
  int registerSeconds(String address) => _cooldown.seconds((
    _Request.register,
    normalizeInstitutionalEmail(address),
  ));
  int forgotSeconds(String address) => _cooldown.seconds((
    _Request.forgot,
    normalizeInstitutionalEmail(address),
  ));
  int get submitSeconds => switch (screen) {
    AuthScreen.verify => _cooldown.seconds((_Request.verify, email)),
    AuthScreen.reset => _cooldown.seconds((_Request.reset, email)),
    _ => 0,
  };

  void go(AuthScreen next, {String? address}) {
    if (busy) return;
    if (address != null) email = normalizeInstitutionalEmail(address);
    _show(next);
    notifyListeners();
  }

  void back() => go(switch (screen) {
    AuthScreen.verify => AuthScreen.register,
    AuthScreen.reset => AuthScreen.forgot,
    _ => AuthScreen.login,
  });

  Future<void> register({
    required String fullName,
    required String address,
    required String password,
    required String confirmation,
  }) async {
    if (busy || !_setEmail(address)) return;
    final name = fullName.trim();
    if (name.length < 2 || name.length > 150) {
      _validation('Ingresa un nombre de 2 a 150 caracteres.');
      return;
    }
    if (!_checkPasswords(password, confirmation)) return;
    await _run(_Request.register, () async {
      final result = await _repository.register(
        fullName: name,
        email: email,
        password: password,
      );
      if (result.status != 'PENDIENTE_VERIFICACION') {
        throw const AuthFailure(
          message: 'No pudimos confirmar el registro. Intenta nuevamente.',
        );
      }
      if (_disposed) return;
      _cooldown.start((_Request.resend, email), _sendInterval);
      _show(
        AuthScreen.verify,
        message: 'Te enviamos un código de verificación.',
      );
    });
  }

  Future<void> verify(String code) async {
    if (!isCompleteAuthCode(code) || submitSeconds > 0) return;
    await _run(_Request.verify, () async {
      await _repository.verify(email: email, code: code);
      if (!_disposed) {
        _show(
          AuthScreen.login,
          message: 'Cuenta verificada. Ya puedes iniciar sesión.',
        );
      }
    });
  }

  Future<void> resend() async {
    if (resendSeconds > 0) return;
    await _run(_Request.resend, () async {
      await _repository.resendVerification(email);
      if (_disposed) return;
      _cooldown.start((_Request.resend, email), _sendInterval);
      codeRevision++;
      notice = _resendNotice;
    });
  }

  Future<void> forgot(String address) async {
    if (busy || forgotSeconds(address) > 0 || !_setEmail(address)) return;
    await _run(_Request.forgot, () async {
      try {
        await _repository.forgotPassword(email);
      } on ApiException catch (error) {
        // A mail-provider failure must not disclose whether the account exists.
        if (error.code != 'MAIL_DELIVERY_FAILED') rethrow;
      }
      if (_disposed) return;
      _cooldown.start((_Request.forgot, email), _sendInterval);
      codeRevision++;
      _show(AuthScreen.reset, message: _forgotNotice);
    });
  }

  Future<void> reset({
    required String code,
    required String password,
    required String confirmation,
  }) async {
    if (busy ||
        !isCompleteAuthCode(code) ||
        submitSeconds > 0 ||
        !_checkPasswords(password, confirmation)) {
      return;
    }
    await _run(_Request.reset, () async {
      await _repository.resetPassword(
        email: email,
        code: code,
        newPassword: password,
      );
      if (!_disposed) {
        _show(
          AuthScreen.login,
          message: 'Contraseña actualizada. Inicia sesión nuevamente',
        );
      }
    });
  }

  Future<void> _run(_Request request, Future<void> Function() action) async {
    if (_disposed || busy || _cooldown.seconds((request, email)) > 0) return;
    busy = true;
    failure = null;
    notifyListeners();
    try {
      await action();
    } on ApiException catch (error) {
      if (!_disposed) {
        final safe = error is AuthFailure ? error : AuthFailure.fromApi(error);
        if (safe.statusCode == 429) {
          _cooldown.start((request, email), safe.retryAfter ?? _sendInterval);
        }
        switch ((request, safe.code)) {
          case (_Request.register, 'MAIL_DELIVERY_FAILED'):
            _show(AuthScreen.verify);
            failure = safe;
          case (_Request.verify, 'EMAIL_ALREADY_VERIFIED'):
            _show(AuthScreen.login, message: safe.message);
          case (
            _,
            'INVALID_CODE' || 'CODE_EXPIRED' || 'CODE_ATTEMPTS_EXCEEDED',
          ):
            codeRevision++;
            failure = safe;
          default:
            failure = safe;
        }
      }
    } on Exception {
      if (!_disposed) {
        failure = const AuthFailure(
          message: 'No pudimos completar la solicitud. Intenta nuevamente.',
        );
      }
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _show(AuthScreen next, {String? message}) {
    screen = next;
    failure = null;
    notice = message;
  }

  bool _setEmail(String address) {
    if (!isInstitutionalEmail(address)) {
      _validation(institutionalEmailHint);
      return false;
    }
    email = normalizeInstitutionalEmail(address);
    return true;
  }

  bool _checkPasswords(String password, String confirmation) {
    if (!meetsAuthPasswordPolicy(password)) {
      _validation(passwordPolicyHint);
      return false;
    }
    if (password != confirmation) {
      _validation('Las contraseñas no coinciden.');
      return false;
    }
    return true;
  }

  void _validation(String message) {
    failure = AuthFailure(message: message);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cooldown.dispose();
    super.dispose();
  }
}
