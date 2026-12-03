import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ulimaespress/app.dart';
import 'package:ulimaespress/core/network/api_client.dart';
import 'package:ulimaespress/core/storage/token_store.dart';
import 'package:ulimaespress/features/auth/data/data_sources/auth_remote_data_source.dart';
import 'package:ulimaespress/features/auth/data/dtos/user_profile_dto.dart';
import 'package:ulimaespress/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:ulimaespress/features/auth/data/repositories/courier_role_repository_impl.dart';
import 'package:ulimaespress/features/auth/data/storage/auth_user_store.dart';
import 'package:ulimaespress/features/auth/data/storage/secure_mode_preference.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/auth/domain/models/user_profile.dart';
import 'package:ulimaespress/features/auth/presentation/app_session_controller.dart';
import 'package:ulimaespress/features/auth/presentation/courier_role_view_model.dart';
import 'package:ulimaespress/features/buyer/domain/purchase.dart';
import 'package:ulimaespress/features/buyer/domain/purchase_repository.dart';
import 'package:ulimaespress/features/courier/domain/models/courier_profile.dart';
import 'package:ulimaespress/features/courier/domain/repositories/courier_repository.dart';
import 'package:ulimaespress/features/delivery/domain/models/delivery_models.dart';
import 'package:ulimaespress/features/delivery/domain/repositories/delivery_repository.dart';

const _userId = 'fixture-account';
const _email = 'courier-fixture@aloe.ulima.edu.pe';
const _token = 'fixture-session-token';
const _pending = {'requestId': 'crr-fixture-1', 'status': 'PENDING'};
const _pendingKey = 'courier_role_request_fixture-account';
const _me = '/api/v1/users/me';
const _request = '$_me/courier-role-request';

void main() {
  setUp(() => _seed());

  test('DTO valida id y estado que confirma el backend', () {
    final request = CourierRoleRequestDto.fromJson(_pending).request;
    expect(request.requestId, 'crr-fixture-1');
    expect(request.status, CourierRoleRequestStatus.pending);
    expect(
      () => CourierRoleRequestDto.fromJson({
        'requestId': 'x',
        'status': 'REJECTED',
      }),
      throwsFormatException,
    );
  });

  testWidgets(
    'Perfil separado del selector, solicitud pendiente y aprobación con JWT anterior',
    (tester) async {
      var approved = false;
      var profileGets = 0;
      var submissions = 0;
      var logouts = 0;
      final server = _Harness((request) async {
        if (request.url.path == '/api/v1/auth/login') {
          expect(request.headers['authorization'], isNull);
          return _json({
            'accessToken': 'fixture-new-token',
            'tokenType': 'Bearer',
            'expiresIn': 3600,
            'user': _profile(courier: true),
          });
        }
        expect(request.headers['authorization'], 'Bearer $_token');
        switch (request.url.path) {
          case _me:
            profileGets++;
            expect(request.method, 'GET');
            return _json(_profile(courier: approved));
          case _request:
            submissions++;
            expect(request.method, 'POST');
            expect(request.body, isEmpty);
            return _json(_pending, 202);
          case '/api/v1/auth/logout':
            logouts++;
            expect(request.method, 'POST');
            return http.Response('', 204);
          default:
            throw StateError('Ruta inesperada');
        }
      });
      await tester.pumpWidget(server.app());
      await tester.pumpAndSettle();
      await _openProfile(tester);
      expect(profileGets, 2); // Restauración y apertura del perfil.
      expect(find.text('¿Quieres ser repartidor?'), findsOneWidget);
      await _tap(tester, 'Solicitar ser repartidor');
      expect(submissions, 1);
      expect(find.text('Solicitud enviada'), findsOneWidget);
      expect(find.text('Solicitar ser repartidor'), findsNothing);
      await _tap(tester, 'Actualizar estado');
      expect(profileGets, 3);
      expect(find.text('Solicitud enviada'), findsOneWidget);

      approved = true;
      await _tap(tester, 'Actualizar estado');
      expect(profileGets, 4);
      expect(find.text('¡Tu solicitud fue aprobada!'), findsOneWidget);
      expect(await server.storage.read(key: 'access_token'), _token);
      expect(await server.storage.read(key: _pendingKey), isNull);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Abrir perfil'));
      await tester.pumpAndSettle();
      expect(find.text('Modo Repartidor'), findsNothing);
      await _tap(tester, 'Ver perfil');
      await _tap(tester, 'Cerrar sesión e iniciar nuevamente');
      expect(logouts, 1);
      expect(find.text('Inicia sesión'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('emailField')))
            .controller
            ?.text,
        _email,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('passwordField')))
            .controller
            ?.text,
        isEmpty,
      );
      expect(await server.storage.read(key: 'access_token'), isNull);
      expect(await server.storage.read(key: 'auth_user'), isNull);
      await tester.enterText(
        find.byKey(const Key('passwordField')),
        'FixtureOnly012',
      );
      await _tap(tester, 'Iniciar sesión');
      expect(
        await server.storage.read(key: 'access_token'),
        'fixture-new-token',
      );
      await tester.tap(find.byTooltip('Abrir perfil'));
      await tester.pumpAndSettle();
      expect(find.text('Modo Repartidor'), findsOneWidget);
    },
  );

  testWidgets(
    'restaura PENDING por usuario y comprueba perfil con el JWT guardado',
    (tester) async {
      _seed(pending: true);
      var profileGets = 0;
      final server = _Harness((request) async {
        expect(request.url.path, _me);
        profileGets++;
        return _json(_profile());
      });
      await tester.pumpWidget(server.app());
      await tester.pumpAndSettle();
      expect(profileGets, 1);
      await _openProfile(tester);
      expect(find.text('Solicitud enviada'), findsOneWidget);
      expect(find.text('Solicitar ser repartidor'), findsNothing);
      expect(await server.role.readPending('another-account'), isNull);
    },
  );

  testWidgets(
    'COURIER habilitado conserva disponibilidad y la entrega al alternar modos',
    (tester) async {
      _seed(courier: true);
      final server = _Harness((request) async {
        expect(request.url.path, _me);
        return _json(_profile(courier: true));
      });
      await tester.pumpWidget(server.app());
      await tester.pumpAndSettle();
      await _openProfile(tester);
      expect(find.text('Modo repartidor habilitado'), findsOneWidget);
      expect(find.text('Solicitar ser repartidor'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await _selectMode(tester, 'Modo Repartidor');
      expect(find.text('OCUPADO'), findsOneWidget);
      final activeDelivery = find.byKey(const Key('activeDelivery'));
      await tester.scrollUntilVisible(activeDelivery, 180);
      await tester.tap(activeDelivery);
      await tester.pumpAndSettle();
      expect(find.text('ID de entrega: fixture-delivery'), findsOneWidget);
      await _selectMode(tester, 'Modo Comprador');
      await _selectMode(tester, 'Modo Repartidor');
      expect(find.text('ID de entrega: fixture-delivery'), findsOneWidget);
      await tester.tap(find.byTooltip('Volver a repartos'));
      await tester.pumpAndSettle();
      expect(find.text('OCUPADO'), findsOneWidget);
      expect(server.courier.profileGets, 1);
      expect(server.courier.availabilityUpdates, 0);
    },
  );

  test('doble POST se bloquea y el 202 se guarda por userId', () async {
    final response = Completer<http.Response>();
    final started = Completer<void>();
    var calls = 0;
    final server = _Harness((request) {
      expect(request.url.path, _request);
      calls++;
      started.complete();
      return response.future;
    });
    final vm = await server.viewModel();
    final first = vm.submit();
    await vm.submit();
    await started.future;
    expect(vm.state, CourierRoleState.requesting);
    expect(calls, 1);
    response.complete(_json(_pending, 202));
    await first;
    expect(vm.state, CourierRoleState.pending);
    expect(
      (await server.role.readPending(_userId))?.requestId,
      'crr-fixture-1',
    );
    await vm.submit();
    expect(calls, 1);
  });

  test(
    '409 COURIER_ALREADY_ENABLED refresca el perfil sin ampliar roles del JWT',
    () async {
      final paths = <String>[];
      final server = _Harness((request) async {
        paths.add(request.url.path);
        return request.url.path == _request
            ? _failure(409, 'COURIER_ALREADY_ENABLED')
            : _json(_profile(courier: true));
      });
      final vm = await server.viewModel();
      await vm.submit();
      expect(paths, [_request, _me]);
      expect(vm.state, CourierRoleState.approvedRelogin);
      expect(server.controller.canUseCourier, isFalse);
      expect(server.controller.session?.user.roles, ['STUDENT']);
      expect(server.controller.session?.accessToken, _token);
    },
  );

  test('401 de solicitud limpia la sesión y deja aviso de login', () async {
    final server = _Harness((_) async => _failure(401, 'UNAUTHORIZED'));
    final vm = await server.viewModel();
    await vm.submit();
    expect(server.controller.state, AppSessionState.signedOut);
    expect(
      server.controller.notice,
      'Tu sesión venció. Inicia sesión nuevamente.',
    );
    expect(await server.storage.read(key: 'access_token'), isNull);
    expect(await server.storage.read(key: 'auth_user'), isNull);
  });

  test(
    '429 aplica Retry-After y vuelve a permitir el POST después del límite',
    () async {
      var now = DateTime.utc(2026);
      var calls = 0;
      final server = _Harness((_) async {
        calls++;
        return calls == 1
            ? _failure(429, 'RATE_LIMITED', retryAfter: '23')
            : _json(_pending, 202);
      });
      final vm = await server.viewModel(now: () => now);
      await vm.submit();
      expect(vm.retrySeconds, 23);
      expect(vm.errorMessage, 'Has realizado demasiados intentos.');
      expect(vm.traceId, 'fixture-trace');
      await vm.submit();
      expect(calls, 1);
      now = now.add(const Duration(seconds: 23));
      await vm.submit();
      expect(calls, 2);
      expect(vm.state, CourierRoleState.pending);
    },
  );

  test('timeout, error de red y 503 conservan elegibilidad y muestran mensajes seguros', () async {
    final timeout = _Harness(
      (_) => Completer<http.Response>().future,
      timeout: const Duration(milliseconds: 5),
    );
    final offline = _Harness(
      (_) async => throw http.ClientException('fixture'),
    );
    final unavailable = _Harness(
      (_) async => _failure(503, 'SERVICE_UNAVAILABLE'),
    );
    for (final (fixture, message) in [
      (timeout, 'La solicitud tardó demasiado.'),
      (offline, 'No pudimos conectarnos.'),
      (unavailable, 'No pudimos procesar la solicitud. Intenta nuevamente.'),
    ]) {
      final vm = await fixture.viewModel();
      await vm.submit();
      expect(vm.state, CourierRoleState.eligible);
      expect(vm.errorMessage, message);
    }
  });
}

void _seed({bool courier = false, bool pending = false}) =>
    FlutterSecureStorage.setMockInitialValues({
      'access_token': _token,
      'auth_user': jsonEncode(_profile(courier: courier)),
      if (pending) _pendingKey: jsonEncode(_pending),
    });

Map<String, Object> _profile({bool courier = false}) => {
  'id': _userId,
  'fullName': 'Cuenta de Prueba',
  'email': _email,
  'roles': ['STUDENT', if (courier) 'COURIER'],
  'courierEnabled': courier,
  'status': 'ACTIVO',
};

http.Response _json(Map<String, Object> json, [int status = 200]) =>
    http.Response(
      jsonEncode(json),
      status,
      headers: {'content-type': 'application/json'},
    );

http.Response _failure(int status, String code, {String? retryAfter}) =>
    http.Response(
      jsonEncode({
        'code': code,
        'traceId': 'fixture-trace',
        'message': 'detalle interno',
      }),
      status,
      headers: {'content-type': 'application/json', 'retry-after': ?retryAfter},
    );

Future<void> _tap(WidgetTester tester, String label) async {
  final item = find.text(label);
  await tester.ensureVisible(item);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Future<void> _openProfile(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Abrir perfil'));
  await tester.pumpAndSettle();
  expect(find.text('Solicitar ser repartidor'), findsNothing);
  await _tap(tester, 'Ver perfil');
}

Future<void> _selectMode(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Abrir perfil'));
  await tester.pumpAndSettle();
  await _tap(tester, label);
}

class _Harness {
  _Harness(
    Future<http.Response> Function(http.Request) respond, {
    Duration timeout = const Duration(seconds: 5),
  }) {
    final client = MockClient(respond);
    addTearDown(client.close);
    final token = SecureTokenStore(storage);
    final remote = AuthRemoteDataSource(
      ApiClient(
        baseUrl: 'https://fixture.invalid',
        client: client,
        tokenStore: token,
        timeout: timeout,
      ),
    );
    auth = AuthRepositoryImpl(
      remoteDataSource: remote,
      tokenStore: token,
      userStore: SecureAuthUserStore(storage),
    );
    role = CourierRoleRepositoryImpl(remote, storage);
  }

  final storage = const FlutterSecureStorage();
  final courier = _CourierRepository();
  late final AuthRepositoryImpl auth;
  late final CourierRoleRepositoryImpl role;
  late final AppSessionController controller;

  Widget app() => UlExpressApp(
    authRepository: auth,
    courierRoleRepository: role,
    purchaseRepository: _PurchaseRepository(),
    courierRepository: courier,
    deliveryRepository: _DeliveryRepository(),
    modePreference: SecureModePreference(storage),
  );

  Future<CourierRoleViewModel> viewModel({DateTime Function()? now}) async {
    controller = AppSessionController(auth);
    addTearDown(controller.dispose);
    const session = AuthSession(
      accessToken: _token,
      user: AuthUser(
        id: _userId,
        email: _email,
        fullName: 'Cuenta de Prueba',
        roles: ['STUDENT'],
        courierEnabled: false,
      ),
    );
    await controller.accept(session);
    final vm = CourierRoleViewModel(role, controller, session, now: now);
    addTearDown(vm.dispose);
    await vm.initialize();
    return vm;
  }
}

class _PurchaseRepository implements PurchaseRepository {
  @override
  Future<List<Cafeteria>> cafeterias() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CourierRepository implements CourierRepository {
  int profileGets = 0;
  int availabilityUpdates = 0;

  @override
  Future<CourierProfile> getProfile() async {
    profileGets++;
    return const CourierProfile(
      id: 'fixture-courier',
      userId: _userId,
      fullName: 'Cuenta de Prueba',
      enabled: true,
      availability: AvailabilityStatus.busy,
      locationConsent: true,
      activeDeliveryId: 'fixture-delivery',
    );
  }

  @override
  Future<CourierProfile> updateAvailability({
    required CourierProfile currentProfile,
    required AvailabilityStatus availability,
    required bool locationConsent,
  }) async {
    availabilityUpdates++;
    return currentProfile;
  }
}

class _DeliveryRepository implements DeliveryRepository {
  @override
  Future<List<DeliveryOffer>> getOffers() async => [];

  @override
  Future<Delivery> getDelivery(String id) async {
    const place = DeliveryPlace(
      label: 'Campus',
      building: 'A',
      latitude: 0,
      longitude: 0,
    );
    return Delivery(
      id: id,
      orderId: 'fixture-order',
      status: DeliveryStatus.assigned,
      updatedAt: DateTime.utc(2026),
      pickup: place,
      dropoff: place,
    );
  }

  @override
  Future<DeliveryTracking> getTracking(String id) async => DeliveryTracking(
    deliveryId: id,
    status: DeliveryStatus.assigned,
    events: [],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
