import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../storage/token_store.dart';
import 'api_exception.dart';

typedef Delay = Future<void> Function(Duration duration);

Future<void> _wait(Duration duration) => Future<void>.delayed(duration);

class ApiClient {
  ApiClient({
    required String baseUrl,
    required http.Client client,
    required TokenStore tokenStore,
    this.timeout = const Duration(seconds: 10),
    this.retryDelays = const [
      Duration(milliseconds: 500),
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 4),
    ],
    this.leaseRetryDelay = const Duration(seconds: 1),
    this.maxLeaseRetries = 2,
    Delay delay = _wait,
  }) : _baseUrl = baseUrl.replaceFirst(RegExp(r'/$'), ''),
       // Named public parameters keep composition readable at the app boundary.
       // ignore: prefer_initializing_formals
       _client = client,
       // ignore: prefer_initializing_formals
       _tokenStore = tokenStore,
       // ignore: prefer_initializing_formals
       _delay = delay;

  final String _baseUrl;
  final http.Client _client;
  final TokenStore _tokenStore;
  final Delay _delay;

  /// Time limit for each attempt. A failover adds about one second to the
  /// first request, so it stays well above that.
  final Duration timeout;

  /// Pauses between automatic retries of safe requests (GET, and POST with an
  /// Idempotency-Key) after a transient failure.
  final List<Duration> retryDelays;

  /// Minimum pause before resending a request refused with NOT_LEASE_HOLDER.
  final Duration leaseRetryDelay;
  final int maxLeaseRetries;

  static const _maxLeaseRetryDelay = Duration(seconds: 2);

  Future<Map<String, dynamic>> get(
    String path, {
    void Function(Map<String, String>)? onResponseHeaders,
  }) => _send('GET', path, onResponseHeaders: onResponseHeaders);

  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    Map<String, String>? headers,
  }) => _send(
    'POST',
    path,
    body: body,
    authenticated: authenticated,
    additionalHeaders: headers,
  );

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) => _send('PATCH', path, body: body);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    Map<String, String>? additionalHeaders,
    void Function(Map<String, String>)? onResponseHeaders,
  }) async {
    // A write is never resent blindly after a gateway error or a timeout: it
    // may have been applied. Only GET and idempotent POSTs (same
    // Idempotency-Key on every attempt) are retried here. Writes are checked
    // by the caller against the resource state before being repeated.
    final safeToRepeat =
        method == 'GET' ||
        (additionalHeaders?.keys.any(
              (name) => name.toLowerCase() == 'idempotency-key',
            ) ??
            false);
    var transientRetries = 0;
    var leaseRetries = 0;
    while (true) {
      try {
        return await _sendOnce(
          method,
          path,
          body: body,
          authenticated: authenticated,
          additionalHeaders: additionalHeaders,
          onResponseHeaders: onResponseHeaders,
        );
      } on ApiException catch (error) {
        if (error.isNotLeaseHolder && leaseRetries < maxLeaseRetries) {
          // The request was refused before being applied: resend it.
          leaseRetries++;
          await _delay(_leasePause(error.retryAfter));
          continue;
        }
        if (safeToRepeat &&
            error.isTransient &&
            transientRetries < retryDelays.length) {
          await _delay(retryDelays[transientRetries++]);
          continue;
        }
        rethrow;
      }
    }
  }

  Duration _leasePause(Duration? retryAfter) {
    if (retryAfter == null || retryAfter < leaseRetryDelay) {
      return leaseRetryDelay;
    }
    return retryAfter > _maxLeaseRetryDelay ? _maxLeaseRetryDelay : retryAfter;
  }

  Future<Map<String, dynamic>> _sendOnce(
    String method,
    String path, {
    Map<String, dynamic>? body,
    required bool authenticated,
    Map<String, String>? additionalHeaders,
    void Function(Map<String, String>)? onResponseHeaders,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (authenticated) {
      final token = await _tokenStore.read();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    if (additionalHeaders != null) headers.addAll(additionalHeaders);

    final request = http.Request(method, Uri.parse('$_baseUrl$path'))
      ..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        code: ApiException.timeoutCode,
        message: 'La solicitud tardó demasiado. Intenta nuevamente.',
      );
    } on http.ClientException {
      throw const ApiException(
        code: ApiException.networkErrorCode,
        message: 'No pudimos conectarnos al servicio. Revisa tu conexión.',
      );
    }

    final content = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = _decode(content);
      onResponseHeaders?.call(response.headers);
      return decoded;
    }
    throw _errorFrom(response, content);
  }

  ApiException _errorFrom(http.Response response, String content) {
    final status = response.statusCode;
    // Proxies answer with an HTML page or an empty body. Only a JSON object
    // carries the service's code and message.
    final decoded = _tryDecodeObject(content);
    final details = decoded['details'];
    final retrySeconds =
        int.tryParse(response.headers['retry-after'] ?? '') ??
        (details is Map && details['retryAfterSeconds'] is int
            ? details['retryAfterSeconds'] as int
            : null);
    final gateway = status == 502 || status == 503 || status == 504;
    final code = decoded['code'] is String
        ? decoded['code'] as String
        : gateway
        ? ApiException.gatewayUnavailable
        : null;
    final message = decoded['message'] is String
        ? decoded['message'] as String
        : gateway
        ? 'El servicio se está reconectando. Intenta nuevamente en unos segundos.'
        : 'No se pudo completar la solicitud.';
    return ApiException(
      statusCode: status,
      code: code,
      message: message,
      retryAfter: retrySeconds != null && retrySeconds >= 0
          ? Duration(seconds: retrySeconds)
          : null,
      traceId: decoded['traceId'] is String
          ? decoded['traceId'] as String
          : response.headers['x-trace-id'],
    );
  }

  Map<String, dynamic> _tryDecodeObject(String body) {
    if (!body.trimLeft().startsWith('{')) return const {};
    try {
      return _decode(body);
    } on ApiException {
      return const {};
    }
  }

  Map<String, dynamic> _decode(String body) {
    if (body.trim().isEmpty) return <String, dynamic>{};
    try {
      final value = jsonDecode(body);
      return value is Map<String, dynamic> ? value : <String, dynamic>{};
    } on FormatException {
      throw const ApiException(
        code: 'INVALID_RESPONSE',
        message: 'El servicio devolvió una respuesta inválida.',
      );
    }
  }
}
