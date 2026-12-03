class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.retryAfter,
    this.traceId,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final Duration? retryAfter;
  final String? traceId;

  @override
  String toString() => message;
}
