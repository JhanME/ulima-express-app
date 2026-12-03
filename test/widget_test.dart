import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/auth/domain/repositories/auth_repository.dart';
import 'package:ulimaespress/features/auth/presentation/login_page.dart';
import 'package:ulimaespress/features/auth/presentation/login_view_model.dart';

void main() {
  testWidgets('login muestra los controles principales del mockup', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp());

    expect(find.text('Inicia sesión'), findsOneWidget);
    expect(find.byKey(const Key('emailField')), findsOneWidget);
    expect(find.byKey(const Key('passwordField')), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets('login valida el correo institucional', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.enterText(
      find.byKey(const Key('emailField')),
      'fixture-only@gmail.com',
    );
    await tester.enterText(
      find.byKey(const Key('passwordField')),
      'FixtureOnly012',
    );
    final loginButton = find.byKey(const Key('loginButton'));
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pump();

    expect(find.byKey(const Key('loginError')), findsOneWidget);
    expect(find.textContaining('correo institucional'), findsOneWidget);
  });
}

Widget _testApp() => MaterialApp(
  home: ChangeNotifierProvider(
    create: (_) => LoginViewModel(_FakeAuthRepository()),
    child: const LoginPage(),
  ),
);

class _FakeAuthRepository implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Future<AuthSession> login({
    required String email,
    required String password,
    bool rememberSession = true,
  }) async {
    return AuthSession(
      accessToken: 'token',
      user: AuthUser(
        id: '1',
        fullName: 'Cuenta de Prueba',
        email: email,
        roles: const ['COURIER'],
      ),
    );
  }

  @override
  Future<void> clearSession() async {}

  @override
  Future<AuthSession?> restoreSession() async => null;
}
