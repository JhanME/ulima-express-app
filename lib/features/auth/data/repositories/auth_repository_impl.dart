import '../../../../core/storage/token_store.dart';
import '../../domain/models/auth_session.dart';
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
  Future<AuthSession> login({
    required String email,
    required String password,
    bool rememberSession = true,
  }) async {
    final dto = await _remoteDataSource.login(email: email, password: password);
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
    return AuthSession(accessToken: token, user: user);
  }

  @override
  Future<void> clearSession() async {
    try {
      await _tokenStore.clear();
    } finally {
      await _userStore.clear();
    }
  }
}
