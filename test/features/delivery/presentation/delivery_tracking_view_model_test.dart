import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:ulimaespress/core/network/api_client.dart';
import 'package:ulimaespress/core/presentation/view_state.dart';
import 'package:ulimaespress/core/storage/token_store.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/delivery/data/data_sources/delivery_remote_data_source.dart';
import 'package:ulimaespress/features/delivery/data/repositories/delivery_repository_impl.dart';
import 'package:ulimaespress/features/delivery/domain/models/delivery_models.dart';
import 'package:ulimaespress/features/delivery/domain/repositories/delivery_repository.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_tracking_page.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_tracking_view_model.dart';

void main() {
  testWidgets('ESC-18: muestra principal, reconexión y respaldo reales', (
    tester,
  ) async {
    final backup = Completer<http.Response>();
    var trackingRequests = 0;
    final vm = _httpViewModel(
      (_) => throw StateError('Se esperaba únicamente GET de seguimiento'),
      trackingHandler: () async {
        trackingRequests++;
        if (trackingRequests == 3) return backup.future;
        return _trackingResponse('delivery-primary');
      },
    );
    await vm.attach(_delivery(DeliveryStatus.pickedUp));
    await _showTrackingPage(tester, vm, showServiceConnection: true);
    await tester.pump();
    expect(find.text('Servicio principal'), findsOneWidget);

    // La consulta 3 tarda más de 1,5 s: se muestra la reconexión.
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('Reconectando…'), findsOneWidget);
    expect(find.text('RECOGIDO'), findsOneWidget);

    backup.complete(_trackingResponse('delivery-backup'));
    // El cuerpo HTTP llega por un stream; el segundo frame pinta el cambio.
    await tester.pump();
    await tester.pump();
    expect(find.text('Servicio de contingencia'), findsOneWidget);
    expect(find.text('Reconectando…'), findsNothing);
    expect(find.text('RECOGIDO'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
    expect(trackingRequests, 3);
  });

  testWidgets('ESC-18: cambio inmediato, sin cabecera, 502 HTML y salida', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    var trackingRequests = 0;
    final vm = _httpViewModel(
      (_) => throw StateError('Se esperaba únicamente GET de seguimiento'),
      trackingHandler: () async {
        trackingRequests++;
        final n = trackingRequests;
        if (n <= 2) {
          return _trackingResponse(
            'delivery-primary',
            name: 'x-delivery-instance',
          );
        }
        if (n == 3) {
          return _trackingResponse(
            'delivery-backup',
            name: 'X-DELIVERY-INSTANCE',
          );
        }
        if (n == 4) return _trackingResponse(null);
        // ApiClient reintenta el GET 4 veces: 5 respuestas 502 seguidas.
        if (n <= 9) return _badGateway();
        return pending.future;
      },
    );
    await vm.attach(_delivery(DeliveryStatus.pickedUp));
    await _showTrackingPage(tester, vm, showServiceConnection: true);
    await tester.pump();
    expect(find.text('Servicio principal'), findsOneWidget);

    // Respuesta inmediata del respaldo: cambia sin pasar por reconexión.
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Servicio de contingencia'), findsOneWidget);
    expect(find.text('Reconectando…'), findsNothing);

    // Sin cabecera: gris «Reconectando…», nunca «sin instancia».
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Reconectando…'), findsOneWidget);

    // 502 HTML de nginx en todos los reintentos: sin excepción y sin perder
    // el estado confirmado.
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(trackingRequests, 9);
    expect(tester.takeException(), isNull);
    expect(find.text('Reconectando…'), findsOneWidget);
    expect(find.text('RECOGIDO'), findsOneWidget);

    // Sale con una consulta en vuelo: no se programan más consultas.
    await tester.pump(const Duration(seconds: 2));
    expect(trackingRequests, 10);
    await tester.pumpWidget(const SizedBox.shrink());
    pending.complete(_trackingResponse('delivery-primary'));
    await tester.pump(const Duration(seconds: 10));
    expect(trackingRequests, 10);
  });

  testWidgets('ESC-18: PATCH 504, GET EN_CAMINO y un solo PATCH', (
    tester,
  ) async {
    final patch = Completer<http.Response>();
    final query = Completer<http.Response>();
    final requests = <String>[];
    final viewModel = _httpViewModel((request) {
      requests.add('${request.method} ${request.url.path}');
      return switch (request.url.path) {
        '$_deliveryPath/start' => patch.future,
        _deliveryPath => query.future,
        _ => throw StateError('Ruta inesperada: ${request.url.path}'),
      };
    });
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));
    await _showTrackingPage(tester, viewModel);

    await tester.tap(_startButton);
    await tester.pump();
    expect(_startEnabled(tester), isFalse);
    expect(find.text('RECOGIDO'), findsOneWidget);
    expect(requests, ['PATCH $_deliveryPath/start']);

    patch.complete(http.Response('', 504));
    await tester.pump();
    expect(find.text('Reconectando…'), findsOneWidget);
    expect(find.text('RECOGIDO'), findsOneWidget);
    expect(_startEnabled(tester), isFalse);

    query.complete(_deliveryResponse('EN_CAMINO'));
    await tester.pumpAndSettle();
    expect(find.text('EN CAMINO'), findsOneWidget);
    expect(find.text('Reconectando…'), findsNothing);
    expect(_startButton, findsNothing);
    expect(requests, ['PATCH $_deliveryPath/start', 'GET $_deliveryPath']);

    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));
    await tester.pumpAndSettle();
    expect(find.text('EN CAMINO'), findsOneWidget);
    expect(_startButton, findsNothing);
  });

  testWidgets('ESC-18: 502/504 HTML, GET RECOGIDO y repite hasta EN_CAMINO', (
    tester,
  ) async {
    final requests = <String>[];
    final patches = [_badGateway(), _gatewayTimeout()];
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'PATCH') {
        return patches.isEmpty
            ? _deliveryResponse('EN_CAMINO')
            : patches.removeAt(0);
      }
      return _deliveryResponse('RECOGIDO');
    });
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));
    await _showTrackingPage(tester, viewModel);

    await tester.tap(_startButton);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('EN CAMINO'), findsOneWidget);
    expect(find.text('Traslado iniciado.'), findsOneWidget);
    expect(viewModel.errorMessage, isNull);
    // Cada repetición va precedida de un GET que confirma RECOGIDO.
    expect(requests, ['PATCH', 'GET', 'PATCH', 'GET', 'PATCH']);
  });

  test('ESC-18: 409 INVALID_DELIVERY_TRANSITION tras reintento refresca '
      'sin error', () async {
    final requests = <String>[];
    var gets = 0;
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'PATCH') {
        return requests.length == 1
            ? _badGateway()
            : http.Response(
                '{"code":"INVALID_DELIVERY_TRANSITION","message":"x"}',
                409,
              );
      }
      // La primera lectura aún ve RECOGIDO; la segunda, el estado real.
      return _deliveryResponse(++gets == 1 ? 'RECOGIDO' : 'EN_CAMINO');
    });
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));

    expect(await viewModel.startTrip(), isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.inTransit);
    expect(viewModel.errorMessage, isNull);
    expect(requests, ['PATCH', 'GET', 'PATCH', 'GET']);
  });

  test('ESC-18: 409 directo muestra el estado real sin error', () async {
    final viewModel = _httpViewModel((request) async {
      if (request.method == 'PATCH') {
        return http.Response(
          '{"code":"INVALID_DELIVERY_TRANSITION","message":"x"}',
          409,
        );
      }
      return _deliveryResponse('EN_CAMINO');
    });
    await viewModel.attach(_delivery(DeliveryStatus.assigned));

    expect(await viewModel.markPickedUp(), isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.inTransit);
    expect(viewModel.errorMessage, isNull);
  });

  testWidgets('ESC-18: GET fallido mantiene el bloqueo hasta otra consulta', (
    tester,
  ) async {
    final requests = <String>[];
    var failingGets = 5; // el intento y los 4 reintentos de ApiClient
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'PATCH') return _badGateway();
      if (failingGets > 0) {
        failingGets--;
        return _badGateway();
      }
      return _deliveryResponse('RECOGIDO');
    });
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));
    await _showTrackingPage(tester, viewModel);

    await tester.tap(_startButton);
    await tester.pumpAndSettle();
    expect(find.text('RECOGIDO'), findsOneWidget);
    expect(_startEnabled(tester), isFalse);
    expect(await viewModel.startTrip(), isFalse);
    expect(requests, ['PATCH', 'GET', 'GET', 'GET', 'GET', 'GET']);

    await tester.tap(find.text('Volver a consultar'));
    await tester.pumpAndSettle();
    expect(_startEnabled(tester), isTrue);
    expect(find.text('Volver a consultar'), findsNothing);
    expect(requests.last, 'GET');
    expect(requests.where((method) => method == 'PATCH'), hasLength(1));
  });

  test('ESC-18: NOT_LEASE_HOLDER se repite directamente, sin GET', () async {
    final requests = <String>[];
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (requests.length == 1) {
        return http.Response('{"code":"NOT_LEASE_HOLDER"}', 503);
      }
      return _deliveryResponse('EN_CAMINO');
    });
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));

    expect(await viewModel.startTrip(), isTrue);
    expect(requests, ['PATCH', 'PATCH']);
  });

  test('ESC-18: 503 sin código consulta antes de repetir', () async {
    final requests = <String>[];
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'PATCH' && requests.length == 1) {
        return http.Response('', 503);
      }
      return _deliveryResponse(
        request.method == 'PATCH' ? 'EN_CAMINO' : 'RECOGIDO',
      );
    });
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));

    expect(await viewModel.startTrip(), isTrue);
    expect(requests, ['PATCH', 'GET', 'PATCH']);
  });

  test('ESC-18: timeout del PATCH se resuelve con GET', () async {
    final requests = <String>[];
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'PATCH') {
        throw TimeoutException('Se agotó el tiempo de espera');
      }
      return _deliveryResponse('EN_CAMINO');
    });
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));

    expect(await viewModel.startTrip(), isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.inTransit);
    expect(requests, ['PATCH', 'GET']);
  });

  test('ESC-18: pickup con 502 no se repite si el GET ya avanzó', () async {
    final requests = <String>[];
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'PATCH') return _badGateway();
      return _deliveryResponse('RECOGIDO');
    });
    await viewModel.attach(_delivery(DeliveryStatus.assigned));

    expect(await viewModel.markPickedUp(), isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.pickedUp);
    expect(requests, ['PATCH', 'GET']);
  });

  test('ESC-18: confirmación OTP con 504 no se repite si ya está '
      'ENTREGADO', () async {
    final requests = <String>[];
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'POST') return _gatewayTimeout();
      return _deliveryResponse('ENTREGADO');
    });
    await viewModel.attach(_delivery(DeliveryStatus.inTransit));

    expect(await viewModel.confirmOtp('135790'), isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.delivered);
    expect(requests, ['POST', 'GET']);
  });

  test(
    'ESC-18: incidencia con 502 no se repite si ya está EN_INCIDENCIA',
    () async {
      final requests = <String>[];
      final viewModel = _httpViewModel((request) async {
        requests.add(request.method);
        if (request.method == 'POST') return _badGateway();
        return _deliveryResponse('EN_INCIDENCIA');
      });
      await viewModel.attach(_delivery(DeliveryStatus.inTransit));

      expect(
        await viewModel.reportIncident(
          type: IncidentType.accident,
          description: 'Accidente menor durante el traslado',
        ),
        isTrue,
      );
      expect(viewModel.delivery?.status, DeliveryStatus.incident);
      expect(requests, ['POST', 'GET']);
    },
  );

  test('ESC-18: abandono con 502 y GET 403 se da por aplicado', () async {
    final requests = <String>[];
    var sessionInvalidated = false;
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'POST') return _badGateway();
      return http.Response('{"code":"FORBIDDEN","message":"x"}', 403);
    }, onSessionInvalid: (_) async => sessionInvalidated = true);
    await viewModel.attach(_delivery(DeliveryStatus.assigned));

    expect(
      await viewModel.abandon(reason: AbandonmentReason.emergency),
      isTrue,
    );
    expect(viewModel.abandoned, isTrue);
    expect(sessionInvalidated, isFalse);
    expect(requests, ['POST', 'GET']);
  });

  test('ESC-18: sin avance tras agotar reintentos no repite más', () async {
    final requests = <String>[];
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'PATCH') return _badGateway();
      return _deliveryResponse('RECOGIDO');
    });
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));

    expect(await viewModel.startTrip(), isFalse);
    expect(viewModel.errorMessage, contains('reconectándose'));
    expect(viewModel.canStartTrip, isTrue);
    // 1 envío + 4 repeticiones, cada una precedida por un GET.
    expect(requests.where((m) => m == 'PATCH'), hasLength(5));
    expect(requests.where((m) => m == 'GET'), hasLength(5));
  });

  testWidgets('ESC-REP-TRAZ-01: RECOGIDO → EN_CAMINO muestra el evento con '
      'actor y hora del servidor', (tester) async {
    _tallScreen(tester);
    var started = false;
    final viewModel = _httpViewModel((request) async {
      if (request.method == 'PATCH') {
        started = true;
        return _deliveryResponse('EN_CAMINO');
      }
      return _deliveryResponse(started ? 'EN_CAMINO' : 'RECOGIDO');
    }, trackingHandler: () async => _historyResponse(started: started));
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));
    await _showTrackingPage(tester, viewModel);

    expect(find.text('Pedido recogido'), findsOneWidget);
    expect(find.text('Traslado iniciado'), findsNothing);

    await tester.tap(_startButton);
    await tester.pumpAndSettle();

    expect(find.text('EN CAMINO'), findsOneWidget);
    final event = find.byKey(const ValueKey('trackingEvent-inTransit'));
    await tester.scrollUntilVisible(event, 200);
    expect(
      find.descendant(of: event, matching: find.text('Traslado iniciado')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: event, matching: find.text('Tú (repartidor)')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: event,
        matching: find.text(
          formatEventTime(DateTime.parse('2026-12-10T21:05:00Z')),
        ),
      ),
      findsOneWidget,
    );
  });

  test('ESC-REP-TRAZ-01: tras la recuperación de ESC-18 también se '
      'actualiza el historial', () async {
    var applied = false;
    final requests = <String>[];
    final viewModel = _httpViewModel((request) async {
      requests.add(request.method);
      if (request.method == 'PATCH') {
        // El backend aplicó el cambio, pero nginx respondió 504.
        applied = true;
        return _gatewayTimeout();
      }
      return _deliveryResponse(applied ? 'EN_CAMINO' : 'RECOGIDO');
    }, trackingHandler: () async => _historyResponse(started: applied));
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));
    expect(viewModel.tracking?.events, hasLength(2));

    expect(await viewModel.startTrip(), isTrue);

    expect(requests, ['PATCH', 'GET']);
    final last = viewModel.tracking!.events.last;
    expect(last.status, DeliveryStatus.inTransit);
    expect(last.actorLabel, 'Tú (repartidor)');
    expect(last.occurredAt, DateTime.utc(2026, 12, 10, 21, 5));
  });

  testWidgets('ESC-REP-TRAZ-01: respuesta antigua sin actorLabel muestra '
      '«Actor no disponible»', (tester) async {
    _tallScreen(tester);
    final viewModel = _httpViewModel(
      (_) => throw StateError('Sin escrituras'),
      trackingHandler: () async => _historyResponse(withActor: false),
    );
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));
    await _showTrackingPage(tester, viewModel);

    expect(find.text('Pedido recogido'), findsOneWidget);
    expect(find.text('Actor no disponible'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ESC-REP-TRAZ-01: al reabrir la misma entrega el historial '
      'sigue visible mientras se recarga', (tester) async {
    _tallScreen(tester);
    var calls = 0;
    final reload = Completer<http.Response>();
    final viewModel = _httpViewModel(
      (_) => throw StateError('Sin escrituras'),
      trackingHandler: () async {
        calls++;
        return calls == 1 ? _historyResponse() : reload.future;
      },
    );
    await viewModel.attach(_delivery(DeliveryStatus.pickedUp));
    await _showTrackingPage(tester, viewModel);
    expect(find.text('Pedido recogido'), findsOneWidget);

    unawaited(viewModel.attach(_delivery(DeliveryStatus.pickedUp)));
    await tester.pump();
    expect(find.text('Pedido recogido'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    reload.complete(_historyResponse());
    await tester.pumpAndSettle();
    expect(find.text('Pedido recogido'), findsOneWidget);
  });

  test('formatEventTime usa la hora local del celular', () {
    final utc = DateTime.utc(2026, 12, 10, 21, 5, 7);
    final local = utc.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    expect(
      formatEventTime(utc),
      '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}:07',
    );
  });

  testWidgets('confirmar OTP cierra el diálogo sin errores de Flutter', (
    tester,
  ) async {
    final repository = _Repository();
    final viewModel = DeliveryTrackingViewModel(repository);
    addTearDown(viewModel.dispose);
    await viewModel.attach(_delivery(DeliveryStatus.inTransit));
    await _showTrackingPage(tester, viewModel);

    await tester.tap(find.byKey(const Key('confirmOtpButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otpField')), '135790');
    await tester.tap(find.text('Confirmar'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(repository.receivedOtp, '135790');
    expect(find.text('ENTREGADO'), findsOneWidget);
  });

  test('procesa pickup, inicio y confirmación OTP', () async {
    final repository = _Repository();
    final viewModel = DeliveryTrackingViewModel(repository);
    await viewModel.attach(_delivery(DeliveryStatus.assigned));

    expect(viewModel.state, ViewState.success);
    expect(await viewModel.markPickedUp(), isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.pickedUp);

    expect(await viewModel.startTrip(), isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.inTransit);

    expect(await viewModel.confirmOtp('135790'), isTrue);
    expect(repository.receivedOtp, '135790');
    expect(viewModel.delivery?.status, DeliveryStatus.delivered);
  });

  test('rechaza OTP que no tenga seis dígitos', () async {
    final repository = _Repository();
    final viewModel = DeliveryTrackingViewModel(repository);
    await viewModel.attach(_delivery(DeliveryStatus.inTransit));

    expect(await viewModel.confirmOtp('123'), isFalse);
    expect(repository.receivedOtp, isNull);
    expect(viewModel.errorMessage, contains('6 dígitos'));
  });

  test('registra abandono antes del recojo', () async {
    final viewModel = DeliveryTrackingViewModel(_Repository());
    await viewModel.attach(_delivery(DeliveryStatus.assigned));

    final accepted = await viewModel.abandon(
      reason: AbandonmentReason.emergency,
      notes: 'Emergencia familiar',
    );

    expect(accepted, isTrue);
    expect(viewModel.abandoned, isTrue);
  });

  test('registra incidencia después del recojo', () async {
    final viewModel = DeliveryTrackingViewModel(_Repository());
    await viewModel.attach(_delivery(DeliveryStatus.inTransit));

    final accepted = await viewModel.reportIncident(
      type: IncidentType.accident,
      description: 'Accidente menor durante el traslado',
    );

    expect(accepted, isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.incident);
  });
}

/// The history sits below the actions: a tall screen keeps it built.
void _tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

const _deliveryPath = '/api/v1/deliveries/delivery-1';
final _startButton = find.byKey(const Key('startTripButton'));

bool _startEnabled(WidgetTester tester) =>
    tester.widget<FilledButton>(_startButton).onPressed != null;

Future<void> _showTrackingPage(
  WidgetTester tester,
  DeliveryTrackingViewModel viewModel, {
  bool showServiceConnection = false,
}) => tester.pumpWidget(
  MaterialApp(
    home: ChangeNotifierProvider.value(
      value: viewModel,
      child: DeliveryTrackingPage(
        showServiceConnection: showServiceConnection,
        user: const AuthUser(
          id: 'courier',
          fullName: 'Jhan Mocaico',
          email: 'courier@example.test',
          roles: ['COURIER'],
        ),
        onLogout: () async {},
        onBack: () {},
        onModeChanged: (_) {},
        onFinished: () {},
      ),
    ),
  ),
);

DeliveryTrackingViewModel _httpViewModel(
  Future<http.Response> Function(http.Request) handler, {
  Future<http.Response> Function()? trackingHandler,
  Future<void> Function(int statusCode)? onSessionInvalid,
}) {
  final client = MockClient((request) async {
    expect(request.headers['Authorization'], 'Bearer token');
    if (request.url.path == '$_deliveryPath/tracking') {
      expect(request.method, 'GET');
      return trackingHandler == null
          ? _trackingResponse(null)
          : trackingHandler();
    }
    return handler(request);
  });
  // Sin esperas reales: los reintentos se cuentan, no se cronometran.
  final api = ApiClient(
    baseUrl: 'https://example.test',
    client: client,
    tokenStore: _TokenStore(),
    delay: (_) async {},
  );
  final vm = DeliveryTrackingViewModel(
    DeliveryRepositoryImpl(DeliveryRemoteDataSource(api)),
    onSessionInvalid: onSessionInvalid,
    delay: (_) async {},
  );
  addTearDown(client.close);
  addTearDown(vm.dispose);
  return vm;
}

http.Response _trackingResponse(
  String? instance, {
  String name = 'X-Delivery-Instance',
}) => http.Response(
  '{"deliveryId":"delivery-1","status":"RECOGIDO","events":[]}',
  200,
  headers: {name: ?instance},
);

/// Tracking with the events stored by the backend. [started] adds the
/// EN_CAMINO event; [withActor] false mimics a backend without actorLabel.
http.Response _historyResponse({bool started = false, bool withActor = true}) {
  Map<String, Object?> event(String status, String at, String label) => {
    'status': status,
    'occurredAt': at,
    'label': label,
    if (withActor) 'actorLabel': 'Tú (repartidor)',
  };
  return http.Response(
    jsonEncode({
      'deliveryId': 'delivery-1',
      'status': started ? 'EN_CAMINO' : 'RECOGIDO',
      'events': [
        event('ASIGNADO', '2026-12-10T20:00:00Z', 'Repartidor asignado'),
        event('RECOGIDO', '2026-12-10T20:30:00Z', 'Pedido recogido'),
        if (started)
          event('EN_CAMINO', '2026-12-10T21:05:00Z', 'Traslado iniciado'),
      ],
    }),
    200,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'x-delivery-instance': 'delivery-primary',
    },
  );
}

http.Response _gatewayTimeout() => http.Response(
  '<html><body><h1>504 Gateway Time-out</h1></body></html>',
  504,
  headers: {'content-type': 'text/html'},
);

http.Response _badGateway() => http.Response(
  '<html><body><h1>502 Bad Gateway</h1></body></html>',
  502,
  headers: {'content-type': 'text/html'},
);

http.Response _deliveryResponse(String status) => http.Response(
  jsonEncode({
    'id': 'delivery-1',
    'orderId': 'order-1',
    'status': status,
    'pickup': {
      'label': 'Cafetería Central',
      'building': 'F',
      'latitude': -12.08,
      'longitude': -76.97,
    },
    'dropoff': {
      'label': 'Aula V-305',
      'building': 'V',
      'latitude': -12.09,
      'longitude': -76.98,
    },
    'updatedAt': '2026-12-02T12:00:00-05:00',
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class _TokenStore implements TokenStore {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> read() async => 'token';

  @override
  Future<void> save(String token, {bool persist = true}) async {}
}

class _Repository implements DeliveryRepository {
  String? receivedOtp;

  @override
  Future<DeliveryTracking> getTracking(String deliveryId) async =>
      DeliveryTracking(
        deliveryId: deliveryId,
        status: DeliveryStatus.assigned,
        events: [
          TrackingEvent(
            status: DeliveryStatus.assigned,
            occurredAt: DateTime(2026, 12, 2),
            label: 'Repartidor asignado',
          ),
        ],
      );

  @override
  Future<Delivery> markPickedUp(String deliveryId) async =>
      _delivery(DeliveryStatus.pickedUp);

  @override
  Future<Delivery> startTrip(String deliveryId) async =>
      _delivery(DeliveryStatus.inTransit);

  @override
  Future<Delivery> confirmDelivery(String deliveryId, String otp) async {
    receivedOtp = otp;
    return _delivery(DeliveryStatus.delivered);
  }

  @override
  Future<DeliveryActionResult> abandonDelivery({
    required String deliveryId,
    required AbandonmentReason reason,
    String? notes,
  }) async => const DeliveryActionResult(
    accepted: true,
    message: 'Reasignación iniciada.',
  );

  @override
  Future<IncidentResult> reportIncident({
    required String deliveryId,
    required IncidentType type,
    required String description,
    List<String> evidenceUrls = const [],
  }) async => IncidentResult(
    incidentId: 'incident-1',
    deliveryId: deliveryId,
    deliveryStatus: DeliveryStatus.incident,
    createdAt: DateTime(2026, 12, 2),
  );

  @override
  Future<Delivery> acceptOffer({
    required String offerId,
    required String idempotencyKey,
  }) => throw UnimplementedError();

  @override
  Future<Delivery> getDelivery(String deliveryId) => throw UnimplementedError();

  @override
  Future<List<DeliveryOffer>> getOffers() => throw UnimplementedError();

  @override
  Future<void> rejectOffer(String offerId) => throw UnimplementedError();
}

Delivery _delivery(DeliveryStatus status) => Delivery(
  id: 'delivery-1',
  orderId: 'order-1',
  courierId: 'courier-1',
  status: status,
  pickup: const DeliveryPlace(
    label: 'Cafetería Central',
    building: 'F',
    latitude: -12.08,
    longitude: -76.97,
  ),
  dropoff: const DeliveryPlace(
    label: 'Aula V-305',
    building: 'V',
    latitude: -12.09,
    longitude: -76.98,
  ),
  assignedAt: DateTime(2026, 12, 2),
  updatedAt: DateTime(2026, 12, 2),
);
