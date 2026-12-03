import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/token_store.dart';
import '../../domain/models/auth_failure.dart';
import '../../domain/models/auth_session.dart';
import '../../domain/models/registration.dart';
import '../../domain/repositories/auth_repository.dart';
import '../data_sources/auth_remote_data_source.dart';
import '../storage/auth_user_store.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required AuthRemoteDataSource remoteDataSource,
    required TokenStore tokenStore,
    required AuthUserStore userStore,
  }) : // Named parameters document the repository collaborators.
       // ignore: prefer_initializing_formals
       _remoteDataSource = remoteDataSource,
       // ignore: prefer_initializing_formals
       _tokenStore = tokenStore,
       // ignore: prefer_initializing_formals
       _userStore = userStore;

  final AuthRemoteDataSource _remoteDataSource;
  final TokenStore _tokenStore;
  final AuthUserStore _userStore;

  @override
  Future<Registration> register({
    required String fullName,
    required String email,
    required String password,
  }) => _guard(
    () async => (await _remoteDataSource.register(
      fullName: fullName,
      email: email,
      password: password,
    )).toDomain(),
  );

  @override
  Future<void> verify({required String email, required String code}) =>
      _guard(() => _remoteDataSource.verify(email, code));

  @override
  Future<void> resendVerification(String email) =>
      _guard(() => _remoteDataSource.resendVerification(email));

  @override
  Future<void> forgotPassword(String email) =>
      _guard(() => _remoteDataSource.forgotPassword(email));

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _guard(
      () => _remoteDataSource.resetPassword(email, code, newPassword),
    );
    await clearSession();
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
    bool rememberSession = true,
  }) async {
    final dto = await _guard(
      () => _remoteDataSource.login(email: email, password: password),
    );
    final session = dto.toDomain();
    try {
      await _tokenStore.save(session.accessToken, persist: rememberSession);
      await _userStore.save(session.user, persist: rememberSession);
    } on Object {
      await clearSession();
      rethrow;
    }
    return session;
  }

  @override
  Future<AuthSession?> restoreSession() async {
    final token = await _tokenStore.read();
    final user = await _userStore.read();
    if (token == null && user == null) return null;
    if (token == null || token.isEmpty || user == null) {
      await clearSession();
      return null;
    }
    final localSession = AuthSession(accessToken: token, user: user);
    try {
      final dto = await _guard(_remoteDataSource.profile);
      return localSession.withProfile(dto.profile);
    } on ApiException catch (failure) {
      if (failure.statusCode == 401 || failure.statusCode == 403) {
        await clearSession();
        return null;
      }
      // Retain local restoration when the gateway is temporarily unavailable.
    } on FormatException {
      await clearSession();
      return null;
    }
    return localSession;
  }

  @override
  Future<void> logout() async {
    try {
      if (await _tokenStore.read() != null) await _remoteDataSource.logout();
    } on ApiException {
      // Local sign-out also works without a connection.
    } finally {
      await clearSession();
    }
  }

  @override
  Future<void> clearSession() async {
    try {
      await _tokenStore.clear();
    } finally {
      await _userStore.clear();
    }
  }

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on ApiException catch (error) {
      throw AuthFailure.fromApi(error);
    } on TypeError {
      throw const AuthFailure(
        code: 'INVALID_RESPONSE',
        message: 'El servicio devolvió una respuesta inválida.',
      );
    }
  }
}
