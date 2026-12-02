import '../models/auth_session.dart';

abstract interface class AuthRepository {
  Future<AuthSession> login({
    required String email,
    required String password,
    bool rememberSession = true,
  });

  Future<AuthSession?> restoreSession();

  Future<void> clearSession();
}
