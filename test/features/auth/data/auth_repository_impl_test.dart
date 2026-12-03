import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ulimaespress/core/network/api_client.dart';
import 'package:ulimaespress/core/storage/token_store.dart';
import 'package:ulimaespress/features/auth/data/data_sources/auth_remote_data_source.dart';
import 'package:ulimaespress/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:ulimaespress/features/auth/data/storage/auth_user_store.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';

void main() {
  test('restaura la sesión cuando token y usuario están presentes', () async {
    final tokenStore = _TokenStore(token: 'stored-token');
    final userStore = _UserStore(user: _user());
    final repository = _repository(tokenStore, userStore);

    final session = await repository.restoreSession();

    expect(session?.accessToken, 'stored-token');
    expect(session?.user.roles, contains('COURIER'));
  });

  test('limpia almacenamiento parcial durante la restauración', () async {
    final tokenStore = _TokenStore(token: 'orphan-token');
    final userStore = _UserStore();
    final repository = _repository(tokenStore, userStore);

    final session = await repository.restoreSession();

    expect(session, isNull);
    expect(tokenStore.wasCleared, isTrue);
    expect(userStore.wasCleared, isTrue);
  });

  test(
    'rememberSession false guarda token y usuario solo en memoria',
    () async {
      final tokenStore = _TokenStore();
      final userStore = _UserStore();
      final repository = _repository(tokenStore, userStore);

      await repository.login(
        email: 'fixture.courier@aloe.ulima.edu.pe',
        password: 'FixtureOnly012',
        rememberSession: false,
      );

      expect(tokenStore.lastPersist, isFalse);
      expect(userStore.lastPersist, isFalse);
    },
  );
}

AuthRepositoryImpl _repository(_TokenStore tokenStore, _UserStore userStore) {
  final client = MockClient(
    (request) async => http.Response(
      request.url.path == '/api/v1/users/me'
          ? '''{"id":"user-1","fullName":"Cuenta de Prueba","email":"fixture.courier@aloe.ulima.edu.pe","roles":["COURIER"],"courierEnabled":true,"status":"ACTIVO"}'''
          : '''{"accessToken":"fixture-token","tokenType":"Bearer","expiresIn":3600,"user":{"id":"user-1","fullName":"Cuenta de Prueba","email":"fixture.courier@aloe.ulima.edu.pe","roles":["COURIER"],"courierEnabled":true}}''',
      200,
      headers: {'content-type': 'application/json'},
    ),
  );
  final apiClient = ApiClient(
    baseUrl: 'https://example.test',
    client: client,
    tokenStore: tokenStore,
  );
  return AuthRepositoryImpl(
    remoteDataSource: AuthRemoteDataSource(apiClient),
    tokenStore: tokenStore,
    userStore: userStore,
  );
}

AuthUser _user() => const AuthUser(
  id: 'user-1',
  fullName: 'Cuenta de Prueba',
  email: 'fixture.courier@aloe.ulima.edu.pe',
  roles: ['COURIER'],
);

class _TokenStore implements TokenStore {
  _TokenStore({this.token});
  String? token;
  bool? lastPersist;
  bool wasCleared = false;

  @override
  Future<void> clear() async {
    token = null;
    wasCleared = true;
  }

  @override
  Future<String?> read() async => token;

  @override
  Future<void> save(String value, {bool persist = true}) async {
    token = value;
    lastPersist = persist;
  }
}

class _UserStore implements AuthUserStore {
  _UserStore({this.user});
  AuthUser? user;
  bool? lastPersist;
  bool wasCleared = false;

  @override
  Future<void> clear() async {
    user = null;
    wasCleared = true;
  }

  @override
  Future<AuthUser?> read() async => user;

  @override
  Future<void> save(AuthUser value, {bool persist = true}) async {
    user = value;
    lastPersist = persist;
  }
}
