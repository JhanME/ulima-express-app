class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.retryAfter,
    this.traceId,
  });

  /// Code used when the gateway answers 502/503/504 without a JSON error,
  /// for example the HTML page nginx returns while an instance fails over.
  static const gatewayUnavailable = 'GATEWAY_UNAVAILABLE';
  static const timeoutCode = 'TIMEOUT';
  static const networkErrorCode = 'NETWORK_ERROR';
  static const notLeaseHolder = 'NOT_LEASE_HOLDER';
  static const invalidDeliveryTransition = 'INVALID_DELIVERY_TRANSITION';

  final String message;
  final int? statusCode;
  final String? code;
  final Duration? retryAfter;
  final String? traceId;

  /// The instance that holds the write lease is changing; the request was not
  /// applied and can be sent again after a short pause.
  bool get isNotLeaseHolder => statusCode == 503 && code == notLeaseHolder;

  /// A failure that should go away on its own after a failover: gateway
  /// errors, timeouts and connection errors. For a write, the outcome is
  /// unknown and the caller must check the state before sending it again.
  bool get isTransient =>
      statusCode == 502 ||
      statusCode == 503 ||
      statusCode == 504 ||
      code == timeoutCode ||
      code == networkErrorCode;

  /// The delivery transition was already applied (or no longer applies).
  bool get isInvalidTransition =>
      statusCode == 409 && code == invalidDeliveryTransition;

  @override
  String toString() => message;
}
