import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/presentation/view_state.dart';
import '../domain/models/auth_failure.dart';
import '../domain/models/auth_validation.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/models/auth_session.dart';
import 'auth_cooldown.dart';

class LoginViewModel extends ChangeNotifier {
  LoginViewModel(this._repository, {this.onAuthenticated, String? initialError})
    : errorMessage = initialError;
  final AuthRepository _repository;
  final ValueChanged<AuthSession>? onAuthenticated;
  late final _cooldown = AuthCooldown(notifyListeners);
  bool _disposed = false;

  ViewState state = ViewState.initial;
  String? errorMessage;
  String? unverifiedEmail;
  bool get isLoading => state == ViewState.loading;
  int get retrySeconds => _cooldown.seconds('login');

  Future<bool> login({
    required String email,
    required String password,
    bool rememberSession = true,
  }) async {
    if (_disposed || isLoading || retrySeconds > 0) return false;
    errorMessage = null;
    unverifiedEmail = null;
    final normalizedEmail = normalizeInstitutionalEmail(email);
    if (!isInstitutionalEmail(normalizedEmail)) {
      state = ViewState.error;
      errorMessage = institutionalEmailHint;
      notifyListeners();
      return false;
    }
    if (password.length < 8) {
      state = ViewState.error;
      errorMessage = 'La contraseña debe tener al menos 8 caracteres.';
      notifyListeners();
      return false;
    }

    state = ViewState.loading;
    notifyListeners();
    try {
      final session = await _repository.login(
        email: normalizedEmail,
        password: password,
        rememberSession: rememberSession,
      );
      if (_disposed) return false;
      state = ViewState.success;
      notifyListeners();
      onAuthenticated?.call(session);
      return true;
    } on ApiException catch (error) {
      if (_disposed) return false;
      final safe = error is AuthFailure ? error : AuthFailure.fromApi(error);
      state = ViewState.error;
      errorMessage = safe.message;
      if (safe.code == 'ACCOUNT_NOT_VERIFIED') {
        unverifiedEmail = normalizedEmail;
      }
      if (safe.statusCode == 429) {
        _cooldown.start(
          'login',
          safe.retryAfter ?? const Duration(seconds: 60),
        );
      }
    } on Object {
      if (_disposed) return false;
      state = ViewState.error;
      errorMessage = 'Ocurrió un error inesperado. Intenta nuevamente.';
    }
    notifyListeners();
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    _cooldown.dispose();
    super.dispose();
  }
}
