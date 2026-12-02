import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/presentation/view_state.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/models/auth_session.dart';

class LoginViewModel extends ChangeNotifier {
  LoginViewModel(this._repository, {this.onAuthenticated, String? initialError})
    : errorMessage = initialError;
  final AuthRepository _repository;
  final ValueChanged<AuthSession>? onAuthenticated;

  ViewState state = ViewState.initial;
  String? errorMessage;
  bool get isLoading => state == ViewState.loading;

  Future<bool> login({
    required String email,
    required String password,
    bool rememberSession = true,
  }) async {
    errorMessage = null;
    final normalizedEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@(aloe\.)?ulima\.edu\.pe$')
        .hasMatch(normalizedEmail)) {
      state = ViewState.error;
      errorMessage =
          'Ingresa tu correo institucional de la Universidad de Lima.';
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
      state = ViewState.success;
      notifyListeners();
      onAuthenticated?.call(session);
      return true;
    } on ApiException catch (error) {
      state = ViewState.error;
      errorMessage = error.statusCode == 401
          ? 'El correo o la contraseña no son correctos.'
          : error.message;
    } on Object {
      state = ViewState.error;
      errorMessage = 'Ocurrió un error inesperado. Intenta nuevamente.';
    }
    notifyListeners();
    return false;
  }
}
