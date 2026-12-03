import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/core/network/api_exception.dart';
import 'package:ulimaespress/core/presentation/view_state.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/auth/domain/repositories/auth_repository.dart';
import 'package:ulimaespress/features/auth/presentation/login_view_model.dart';

void main() {
  test('login exitoso termina en success', () async {
    final viewModel = LoginViewModel(_AuthRepository());
    final result = await viewModel.login(
      email: 'fixture.courier@aloe.ulima.edu.pe',
      password: 'FixtureOnly012',
    );
    expect(result, isTrue);
    expect(viewModel.state, ViewState.success);
  });

  test('401 presenta un mensaje de credenciales', () async {
    final viewModel = LoginViewModel(_AuthRepository(shouldFail: true));
    final result = await viewModel.login(
      email: 'fixture.courier@aloe.ulima.edu.pe',
      password: 'FixtureOnly012',
    );
    expect(result, isFalse);
    expect(viewModel.state, ViewState.error);
    expect(viewModel.errorMessage, contains('contraseña'));
  });

  test('acepta una cuenta compradora sin rol de repartidor', () async {
    final repository = _AuthRepository(roles: const ['STUDENT']);
    AuthSession? authenticated;
    final viewModel = LoginViewModel(
      repository,
      onAuthenticated: (session) => authenticated = session,
    );

    final result = await viewModel.login(
      email: 'fixture.student@aloe.ulima.edu.pe',
      password: 'FixtureOnly012',
    );

    expect(result, isTrue);
    expect(repository.wasCleared, isFalse);
    expect(authenticated?.user.roles, ['STUDENT']);
  });
}

class _AuthRepository implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  _AuthRepository({this.shouldFail = false, this.roles = const ['COURIER']});
  final bool shouldFail;
  final List<String> roles;
  bool wasCleared = false;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
    bool rememberSession = true,
  }) async {
    if (shouldFail) {
      throw const ApiException(message: 'Unauthorized', statusCode: 401);
    }
    return AuthSession(
      accessToken: 'token',
      user: AuthUser(
        id: 'user-1',
        fullName: 'Cuenta de Prueba',
        email: email,
        roles: roles,
      ),
    );
  }

  @override
  Future<void> clearSession() async => wasCleared = true;

  @override
  Future<AuthSession?> restoreSession() async => null;
}
