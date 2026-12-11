import '../../../../core/network/api_client.dart';
import '../../domain/models/delivery_models.dart';
import '../dtos/delivery_dtos.dart';

class DeliveryRemoteDataSource {
  const DeliveryRemoteDataSource(this._apiClient);
  final ApiClient _apiClient;

  Future<OffersResponseDto> getOffers() async => OffersResponseDto.fromJson(
    await _apiClient.get('/api/v1/delivery-offers?status=PENDING'),
  );

  Future<DeliveryDto> acceptOffer({
    required String offerId,
    required String idempotencyKey,
  }) async => DeliveryDto.fromJson(
    await _apiClient.post(
      '/api/v1/delivery-offers/$offerId/accept',
      headers: {'Idempotency-Key': idempotencyKey},
    ),
  );

  Future<void> rejectOffer(String offerId) async {
    await _apiClient.post('/api/v1/delivery-offers/$offerId/reject');
  }

  Future<DeliveryDto> getDelivery(String deliveryId) async =>
      DeliveryDto.fromJson(
        await _apiClient.get('/api/v1/deliveries/$deliveryId'),
      );

  Future<DeliveryDto> markPickedUp(String deliveryId) async =>
      DeliveryDto.fromJson(
        await _apiClient.patch('/api/v1/deliveries/$deliveryId/pickup'),
      );

  Future<DeliveryDto> startTrip(String deliveryId) async =>
      DeliveryDto.fromJson(
        await _apiClient.patch('/api/v1/deliveries/$deliveryId/start'),
      );

  Future<TrackingResponseDto> getTracking(String deliveryId) async {
    String? serviceInstance;
    final body = await _apiClient.get(
      '/api/v1/deliveries/$deliveryId/tracking',
      onResponseHeaders: (headers) {
        for (final header in headers.entries) {
          if (header.key.toLowerCase() == 'x-delivery-instance') {
            final value = header.value.trim().toLowerCase();
            serviceInstance = value.isEmpty ? null : value;
            break;
          }
        }
      },
    );
    return TrackingResponseDto.fromJson(body, serviceInstance: serviceInstance);
  }

  Future<DeliveryDto> confirmDelivery(String deliveryId, String otp) async =>
      DeliveryDto.fromJson(
        await _apiClient.post(
          '/api/v1/deliveries/$deliveryId/confirmation',
          body: {'code': otp},
        ),
      );

  Future<ActionResponseDto> abandonDelivery({
    required String deliveryId,
    required AbandonmentReason reason,
    String? notes,
  }) async => ActionResponseDto.fromJson(
    await _apiClient.post(
      '/api/v1/deliveries/$deliveryId/abandonment',
      body: {
        'reason': reason.apiValue,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    ),
  );

  Future<IncidentResponseDto> reportIncident({
    required String deliveryId,
    required IncidentType type,
    required String description,
    List<String> evidenceUrls = const [],
  }) async => IncidentResponseDto.fromJson(
    await _apiClient.post(
      '/api/v1/deliveries/$deliveryId/incident',
      body: {
        'type': type.apiValue,
        'description': description.trim(),
        'evidenceUrls': evidenceUrls,
      },
    ),
  );
}
