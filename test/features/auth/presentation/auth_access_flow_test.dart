import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ulimaespress/core/network/api_client.dart';
import 'package:ulimaespress/core/storage/token_store.dart';
import 'package:ulimaespress/features/auth/data/data_sources/auth_remote_data_source.dart';
import 'package:ulimaespress/features/auth/data/dtos/login_response_dto.dart';
import 'package:ulimaespress/features/auth/data/dtos/registration_dto.dart';
import 'package:ulimaespress/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:ulimaespress/features/auth/data/storage/auth_user_store.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_failure.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_validation.dart';
import 'package:ulimaespress/features/auth/presentation/auth_access_page.dart';
import 'package:ulimaespress/features/auth/presentation/auth_access_view_model.dart';

const _email = 'fixture.qa@aloe.ulima.edu.pe';
const _password = 'FixtureOnly012';
const _code = '135790';
const _name = 'Cuenta de Prueba';
const _user = {
  'id': 'fixture-user',
  'fullName': _name,
  'email': _email,
  'roles': ['STUDENT'],
  'courierEnabled': false,
  'status': 'ACTIVO',
};
const _login = {
  'accessToken': 'fixture-jwt',
  'tokenType': 'Bearer',
  'expiresIn': 3600,
  'user': _user,
};

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  for (final email in [' FIXTURE@ALOE.ULIMA.EDU.PE ', 'fixture@ulima.edu.pe']) {
    test('acepta dominio institucional: $email', () {
      expect(isInstitutionalEmail(email), isTrue);
    });
  }
  for (final email in ['fixture@gmail.com', 'fixture@ulima.edu.pe.invalid']) {
    test('rechaza dominio no institucional: $email', () {
      expect(isInstitutionalEmail(email), isFalse);
    });
  }

  test('DTO de registro y DTO de sesión canónicos', () {
    final registration = RegistrationDto.fromJson({
      'userId': 'fixture-user',
      'status': 'PENDIENTE_VERIFICACION',
    }).toDomain();
    expect(registration.userId, 'fixture-user');
    expect(registration.status, 'PENDIENTE_VERIFICACION');
    final login = LoginResponseDto.fromJson(_login);
    expect(login.tokenType, 'Bearer');
    expect(login.expiresIn, 3600);
    expect(login.toDomain().user.courierEnabled, isFalse);
  });

  testWidgets(
    'registro navega a verificación y bloquea doble envío e ingreso incompleto',
    (tester) async {
      final pending = Completer<http.Response>();
      final requests = <http.Request>[];
      final repo = _repository((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/register')) return pending.future;
        return _json({'verified': true}, 200);
      });
      await _pump(tester, repo);
      await _tapText(tester, 'Crear cuenta');
      await _enter(tester, 'authFullName', '  $_name  ');
      await _enter(tester, 'authEmail', '  ${_email.toUpperCase()}  ');
      await _enter(tester, 'authPassword', _password);
      await _enter(tester, 'authConfirmation', _password);

      final submit = find.byKey(const Key('authSubmit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.tap(submit); // Dos eventos antes de repintar.
      await tester.pump();
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(requests, hasLength(1));
      _expectRequest(requests.single, 'register', {
        'fullName': _name,
        'email': _email,
        'password': _password,
      });
      pending.complete(
        _json({
          'userId': 'fixture-user',
          'status': 'PENDIENTE_VERIFICACION',
        }, 201),
      );
      await tester.pumpAndSettle();
      expect(find.text('Verifica tu correo'), findsOneWidget);
      expect(find.textContaining(_email), findsOneWidget);
      expect(find.textContaining('Reenviar código en'), findsOneWidget);
      await _enter(tester, 'authCode', '135');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(requests, hasLength(1));
      await _enter(tester, 'authCode', _code);
      await _tapText(tester, 'Verificar cuenta');
      _expectRequest(requests.last, 'verify', {'email': _email, 'code': _code});
      expect(
        find.text('Cuenta verificada. Ya puedes iniciar sesión.'),
        findsOneWidget,
      );
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
    },
  );

  testWidgets(
    'login no verificado conserva el correo y limpia códigos rechazados',
    (tester) async {
      var codeError = 'INVALID_CODE';
      await _pump(
        tester,
        _repository((request) async {
          if (request.url.path.endsWith('/login')) {
            return _error('ACCOUNT_NOT_VERIFIED', 403);
          }
          return _error(codeError, 400);
        }),
      );
      await _enter(tester, 'emailField', _email.toUpperCase());
      await _enter(tester, 'passwordField', _password);
      await _tapText(tester, 'Iniciar sesión');
      expect(
        find.text('Verifica tu correo institucional antes de iniciar sesión.'),
        findsOneWidget,
      );
      await _tapText(tester, 'Verificar cuenta');
      expect(find.textContaining(_email), findsOneWidget);
      expect(find.byKey(const Key('passwordField')), findsNothing);
      await _enter(tester, 'authCode', _code);
      await _tapText(tester, 'Verificar cuenta');
      expect(find.textContaining('El código no es correcto'), findsOneWidget);
      final code = find.byKey(const Key('authCode'));
      expect(tester.widget<TextField>(code).controller?.text, isEmpty);
      codeError = 'CODE_EXPIRED';
      await _enter(tester, 'authCode', _code);
      await _tapText(tester, 'Verificar cuenta');
      expect(find.textContaining('El código venció'), findsOneWidget);
      expect(find.text('Reenviar código'), findsOneWidget);
      await _tapText(tester, 'Cambiar correo');
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('authEmail')))
            .controller
            ?.text,
        _email,
      );
    },
  );

  test(
    'resend acepta respuesta genérica y aplica cooldown y Retry-After',
    () async {
      var now = DateTime.utc(2026, 1, 1);
      var sends = 0;
      final vm = AuthAccessViewModel(
        _repository((request) async {
          _expectRequest(request, 'verification/resend', {'email': _email});
          sends++;
          if (sends == 1) {
            return _error('VERIFICATION_RESEND_RATE_LIMITED', 429, retry: '83');
          }
          return _json({'message': 'Respuesta del servidor'}, 202);
        }),
        now: () => now,
      );
      addTearDown(vm.dispose);
      vm.go(AuthScreen.verify, address: _email);
      await vm.resend();
      expect(vm.failure?.retryAfter, const Duration(seconds: 83));
      expect(vm.failure?.traceId, 'fixture-trace');
      expect(vm.resendSeconds, 83);
      await vm.resend();
      expect(sends, 1);
      now = now.add(const Duration(seconds: 83));
      await vm.resend();
      expect(sends, 2);
      expect(vm.resendSeconds, 60);
      expect(vm.notice, contains('Si corresponde'));
    },
  );

  testWidgets(
    'forgot es genérico y reset valida antes de enviar y borra la sesión',
    (tester) async {
      await const FlutterSecureStorage().write(
        key: 'access_token',
        value: 'fixture-old-token',
      );
      await const FlutterSecureStorage().write(
        key: 'auth_user',
        value: jsonEncode(_user),
      );
      final requests = <http.Request>[];
      await _pump(
        tester,
        _repository((request) async {
          requests.add(request);
          return request.url.path.endsWith('/forgot')
              ? _json({'message': 'Texto del servidor'}, 202)
              : _json({'passwordReset': true}, 200);
        }),
      );
      await _tapText(tester, 'Olvidé mi contraseña');
      await _enter(tester, 'authEmail', _email);
      await _tapText(tester, 'Solicitar código');
      expect(
        find.text('Si la cuenta existe, enviaremos un código a ese correo.'),
        findsOneWidget,
      );
      _expectRequest(requests.single, 'password/forgot', {'email': _email});
      await _enter(tester, 'authCode', _code);
      await _enter(tester, 'authPassword', 'sinDigitos');
      await _enter(tester, 'authConfirmation', 'sinDigitos');
      await _tapText(tester, 'Actualizar contraseña');
      expect(
        find.textContaining('al menos una letra y un número'),
        findsWidgets,
      );
      expect(requests, hasLength(1));
      await _enter(tester, 'authPassword', _password);
      await _tapText(tester, 'Actualizar contraseña');
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      expect(requests, hasLength(1));
      await _enter(tester, 'authConfirmation', _password);
      await _tapText(tester, 'Actualizar contraseña');
      _expectRequest(requests.last, 'password/reset', {
        'email': _email,
        'code': _code,
        'newPassword': _password,
      });
      expect(
        find.text('Contraseña actualizada. Inicia sesión nuevamente'),
        findsOneWidget,
      );
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
    },
  );

  test(
    '503 de recuperación no revela datos SMTP ni si la cuenta existe',
    () async {
      final vm = AuthAccessViewModel(
        _repository((_) async => _error('MAIL_DELIVERY_FAILED', 503)),
      );
      addTearDown(vm.dispose);
      vm.go(AuthScreen.forgot);
      await vm.forgot(_email);
      expect(vm.screen, AuthScreen.reset);
      expect(
        vm.notice,
        'Si la cuenta existe, enviaremos un código a ese correo.',
      );
      expect(vm.failure, isNull);
    },
  );

  test('503 de registro permite verificar la cuenta pendiente o pedir nuevo código', () async {
    final vm = AuthAccessViewModel(
      _repository((_) async => _error('MAIL_DELIVERY_FAILED', 503)),
    );
    addTearDown(vm.dispose);
    await vm.register(
      fullName: _name,
      address: _email,
      password: _password,
      confirmation: _password,
    );
    expect(vm.screen, AuthScreen.verify);
    expect(vm.failure?.message, contains('No pudimos enviar el correo'));
    expect(vm.failure?.message, isNot(contains('detalle interno')));
    expect(vm.resendSeconds, 0);
  });

  test('login es la única operación que guarda JWT; restauración detecta revocación', () async {
    var revoked = false;
    final repo = _repository((request) async {
      if (request.method == 'POST') {
        _expectRequest(request, 'login', {
          'email': _email,
          'password': _password,
        });
        return _json(_login, 200);
      }
      expect(request.url.path, '/api/v1/users/me');
      expect(request.headers['authorization'], 'Bearer fixture-jwt');
      return revoked ? _error('UNAUTHORIZED', 401) : _json(_user, 200);
    });
    await repo.login(email: _email, password: _password);
    final storage = await const FlutterSecureStorage().readAll();
    expect(storage.keys, unorderedEquals(['access_token', 'auth_user']));
    expect(storage['access_token'], 'fixture-jwt');
    expect(storage.values.join(), isNot(contains(_password)));
    expect(storage.values.join(), isNot(contains(_code)));
    expect((await repo.restoreSession())?.user.roles, ['STUDENT']);
    revoked = true;
    expect(await repo.restoreSession(), isNull);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });

  test('distingue timeout y falta de red', () async {
    final wait = Completer<http.Response>();
    final timed = _repository(
      (_) => wait.future,
      timeout: const Duration(milliseconds: 5),
    );
    await expectLater(
      timed.forgotPassword(_email),
      throwsA(isA<AuthFailure>().having((e) => e.code, 'code', 'TIMEOUT')),
    );
    wait.complete(_json({}, 202));
    final offline = _repository(
      (_) async => throw http.ClientException('fixture offline'),
    );
    await expectLater(
      offline.forgotPassword(_email),
      throwsA(
        isA<AuthFailure>().having((e) => e.code, 'code', 'NETWORK_ERROR'),
      ),
    );
  });

  testWidgets('login respeta Retry-After aunque el gateway omita el JSON', (
    tester,
  ) async {
    var attempts = 0;
    await _pump(
      tester,
      _repository((_) async {
        attempts++;
        return http.Response(
          '<html>detalle interno</html>',
          429,
          headers: {'retry-after': '17'},
        );
      }),
    );
    await _enter(tester, 'emailField', _email);
    await _enter(tester, 'passwordField', _password);
    await _tapText(tester, 'Iniciar sesión');
    expect(find.text('Reintenta en 17 s'), findsOneWidget);
    expect(find.textContaining('detalle interno'), findsNothing);
    final submit = tester.widget<FilledButton>(
      find.byKey(const Key('loginButton')),
    );
    expect(submit.onPressed, isNull);
    expect(attempts, 1);
  });
}

AuthRepositoryImpl _repository(
  Future<http.Response> Function(http.Request) respond, {
  Duration timeout = const Duration(seconds: 5),
}) {
  final client = MockClient(respond);
  addTearDown(client.close);
  const storage = FlutterSecureStorage();
  final token = SecureTokenStore(storage);
  return AuthRepositoryImpl(
    remoteDataSource: AuthRemoteDataSource(
      ApiClient(
        baseUrl: 'https://fixture.invalid',
        client: client,
        tokenStore: token,
        timeout: timeout,
      ),
    ),
    tokenStore: token,
    userStore: SecureAuthUserStore(storage),
  );
}

Future<void> _pump(WidgetTester tester, AuthRepositoryImpl repo) =>
    tester.pumpWidget(
      MaterialApp(
        home: AuthAccessPage(repository: repo, onAuthenticated: (_) {}),
      ),
    );

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final field = find.byKey(Key(key));
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pump();
}

Future<void> _tapText(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void _expectRequest(
  http.Request request,
  String route,
  Map<String, String> body,
) {
  expect(request.method, 'POST');
  expect(request.url.path, '/api/v1/auth/$route');
  expect(request.headers['authorization'], isNull);
  expect(jsonDecode(request.body), body);
}

http.Response _json(Map<String, Object?> body, int status, {String? retry}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {
        'content-type': 'application/json; charset=utf-8',
        'retry-after': ?retry,
      },
    );

http.Response _error(String code, int status, {String? retry}) => _json(
  {'code': code, 'traceId': 'fixture-trace', 'message': 'detalle interno'},
  status,
  retry: retry,
);
