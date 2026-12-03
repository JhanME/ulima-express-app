import '../models/auth_session.dart';
import '../models/registration.dart';

abstract interface class AuthRepository {
  Future<Registration> register({
    required String fullName,
    required String email,
    required String password,
  });
  Future<void> verify({required String email, required String code});
  Future<void> resendVerification(String email);
  Future<void> forgotPassword(String email);
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });
  Future<AuthSession> login({
    required String email,
    required String password,
    bool rememberSession = true,
  });

  Future<AuthSession?> restoreSession();

  Future<void> clearSession();

  Future<void> logout();
}
