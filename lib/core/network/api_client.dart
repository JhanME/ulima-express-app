import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../storage/token_store.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    required String baseUrl,
    required http.Client client,
    required TokenStore tokenStore,
    this.timeout = const Duration(seconds: 15),
  }) : _baseUrl = baseUrl.replaceFirst(RegExp(r'/$'), ''),
       // Named public parameters keep composition readable at the app boundary.
       // ignore: prefer_initializing_formals
       _client = client,
       // ignore: prefer_initializing_formals
       _tokenStore = tokenStore;

  final String _baseUrl;
  final http.Client _client;
  final TokenStore _tokenStore;
  final Duration timeout;

  Future<Map<String, dynamic>> get(String path) => _send('GET', path);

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

    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      final content = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return _decode(content);
      }
      // Proxies may return HTML or an empty body. Keep the HTTP status.
      Map<String, dynamic> decoded;
      try {
        decoded = _decode(content);
      } on ApiException {
        decoded = const {};
      }
      final details = decoded['details'];
      final retrySeconds =
          int.tryParse(response.headers['retry-after'] ?? '') ??
          (details is Map && details['retryAfterSeconds'] is int
              ? details['retryAfterSeconds'] as int
              : null);
      throw ApiException(
        statusCode: response.statusCode,
        code: decoded['code'] is String ? decoded['code'] as String : null,
        message: decoded['message'] is String
            ? decoded['message'] as String
            : 'No se pudo completar la solicitud.',
        retryAfter: retrySeconds != null && retrySeconds >= 0
            ? Duration(seconds: retrySeconds)
            : null,
        traceId: decoded['traceId'] is String
            ? decoded['traceId'] as String
            : response.headers['x-trace-id'],
      );
    } on TimeoutException {
      throw const ApiException(
        code: 'TIMEOUT',
        message: 'La solicitud tardó demasiado. Intenta nuevamente.',
      );
    } on http.ClientException {
      throw const ApiException(
        code: 'NETWORK_ERROR',
        message: 'No pudimos conectarnos al servicio. Revisa tu conexión.',
      );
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
