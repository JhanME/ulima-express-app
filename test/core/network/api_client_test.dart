import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ulimaespress/core/network/api_client.dart';
import 'package:ulimaespress/core/network/api_exception.dart';
import 'package:ulimaespress/core/storage/token_store.dart';

void main() {
  group('errores del gateway', () {
    for (final status in [502, 503, 504]) {
      test(
        '$status con HTML de nginx es ApiException, no FormatException',
        () async {
          final harness = _Harness((_) async => _html(status));

          final error = await _failure(harness.api.patch('/api/v1/x/start'));

          expect(error.statusCode, status);
          expect(error.code, ApiException.gatewayUnavailable);
          expect(error.isTransient, isTrue);
          expect(harness.requests, hasLength(1));
        },
      );
    }

    test('503 JSON conserva el código del servicio', () async {
      final harness = _Harness(
        (_) async => http.Response('{"code":"OTHER","message":"m"}', 503),
      );

      final error = await _failure(harness.api.patch('/x'));

      expect(error.code, 'OTHER');
      expect(error.message, 'm');
    });

    test('400 JSON se interpreta como antes', () async {
      final harness = _Harness(
        (_) async => http.Response(
          '{"code":"VALIDATION","message":"Dato inválido","traceId":"t-1"}',
          400,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );

      final error = await _failure(harness.api.post('/x'));

      expect(error.statusCode, 400);
      expect(error.code, 'VALIDATION');
      expect(error.message, 'Dato inválido');
      expect(error.traceId, 't-1');
      expect(error.isTransient, isFalse);
    });
  });

  test('el timeout por intento es de al menos 10 s', () {
    final api = _Harness((_) async => http.Response('{}', 200)).api;
    expect(api.timeout, greaterThanOrEqualTo(const Duration(seconds: 10)));
  });

  test('timeout de escritura es TIMEOUT y no se repite', () async {
    final harness = _Harness(
      (_) => Completer<http.Response>().future,
      timeout: const Duration(milliseconds: 20),
    );

    final error = await _failure(harness.api.patch('/x'));

    expect(error.code, ApiException.timeoutCode);
    expect(harness.requests, hasLength(1));
  });

  group('reintento de GET', () {
    test('se recupera tras 502, 504, timeout y error de conexión', () async {
      var calls = 0;
      final harness = _Harness((_) async {
        calls++;
        return switch (calls) {
          1 => _html(502),
          2 => _html(504),
          3 => throw TimeoutException('lento'),
          4 => throw http.ClientException('sin red'),
          _ => http.Response('{"ok":true}', 200),
        };
      });

      final body = await harness.api.get('/api/v1/deliveries/d-1');

      expect(body, {'ok': true});
      expect(harness.requests, hasLength(5));
      expect(harness.delays, const [
        Duration(milliseconds: 500),
        Duration(seconds: 1),
        Duration(seconds: 2),
        Duration(seconds: 4),
      ]);
    });

    test('se rinde tras unos 10 s de reintentos', () async {
      final harness = _Harness((_) async => _html(502));

      final error = await _failure(harness.api.get('/x'));

      expect(error.statusCode, 502);
      expect(harness.requests, hasLength(5));
      final waited = harness.delays.fold(Duration.zero, (a, b) => a + b);
      expect(waited, const Duration(milliseconds: 7500));
    });

    test('no repite errores definitivos', () async {
      final harness = _Harness(
        (_) async => http.Response('{"code":"NOT_FOUND"}', 404),
      );

      await _failure(harness.api.get('/x'));

      expect(harness.requests, hasLength(1));
    });
  });

  group('escrituras', () {
    for (final method in ['PATCH', 'POST']) {
      test('$method no se repite a ciegas tras 502', () async {
        final harness = _Harness((_) async => _html(502));

        await _failure(
          method == 'PATCH' ? harness.api.patch('/x') : harness.api.post('/x'),
        );

        expect(harness.requests, hasLength(1));
        expect(harness.delays, isEmpty);
      });
    }

    test('accept repite con la misma Idempotency-Key', () async {
      var calls = 0;
      final harness = _Harness((_) async {
        calls++;
        return calls < 3 ? _html(calls == 1 ? 502 : 504) : _json('{}');
      });

      await harness.api.post(
        '/api/v1/delivery-offers/o-1/accept',
        headers: {'Idempotency-Key': 'key-1'},
      );

      expect(harness.requests, hasLength(3));
      expect(
        harness.requests.map((r) => r.headers['Idempotency-Key']),
        everyElement('key-1'),
      );
    });

    test('NOT_LEASE_HOLDER se repite directamente tras 1–2 s', () async {
      var calls = 0;
      final harness = _Harness((_) async {
        calls++;
        if (calls == 1) return _lease();
        if (calls == 2) return _lease(retryAfter: 5);
        return _json('{"status":"EN_CAMINO"}');
      });

      final body = await harness.api.patch('/x/start');

      expect(body['status'], 'EN_CAMINO');
      expect(harness.requests, hasLength(3));
      expect(harness.delays, const [
        Duration(seconds: 1),
        Duration(seconds: 2),
      ]);
    });

    test('NOT_LEASE_HOLDER persistente termina en error', () async {
      final harness = _Harness((_) async => _lease());

      final error = await _failure(harness.api.patch('/x/start'));

      expect(error.isNotLeaseHolder, isTrue);
      expect(harness.requests, hasLength(3));
    });
  });

  test('2xx con cuerpo no JSON es INVALID_RESPONSE', () async {
    final harness = _Harness((_) async => _html(200));

    final error = await _failure(harness.api.get('/x'));

    expect(error.code, 'INVALID_RESPONSE');
    expect(harness.requests, hasLength(1));
  });
}

class _Harness {
  _Harness(
    Future<http.Response> Function(http.Request) handler, {
    Duration timeout = const Duration(seconds: 10),
  }) {
    api = ApiClient(
      baseUrl: 'http://gateway.test',
      client: MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
      tokenStore: _TokenStore(),
      timeout: timeout,
      delay: (duration) async => delays.add(duration),
    );
  }

  late final ApiClient api;
  final requests = <http.Request>[];
  final delays = <Duration>[];
}

Future<ApiException> _failure(Future<Object?> call) async {
  try {
    await call;
  } on ApiException catch (error) {
    return error;
  }
  fail('Se esperaba ApiException');
}

http.Response _html(int status) => http.Response(
  '<html><body><center><h1>$status</h1></center><hr>nginx</body></html>',
  status,
  headers: {'content-type': 'text/html'},
);

http.Response _json(String body) =>
    http.Response(body, 200, headers: {'content-type': 'application/json'});

http.Response _lease({int? retryAfter}) => http.Response(
  '{"code":"NOT_LEASE_HOLDER","message":"Sin lease"}',
  503,
  headers: {if (retryAfter != null) 'retry-after': '$retryAfter'},
);

class _TokenStore implements TokenStore {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> read() async => 'token';

  @override
  Future<void> save(String token, {bool persist = true}) async {}
}
