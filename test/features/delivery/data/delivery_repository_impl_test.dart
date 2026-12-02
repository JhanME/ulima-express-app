import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ulimaespress/core/network/api_client.dart';
import 'package:ulimaespress/core/storage/token_store.dart';
import 'package:ulimaespress/features/delivery/data/data_sources/delivery_remote_data_source.dart';
import 'package:ulimaespress/features/delivery/data/repositories/delivery_repository_impl.dart';
import 'package:ulimaespress/features/delivery/domain/models/delivery_models.dart';

void main() {
  test('repository consume /api/v1 y mapea ofertas', () async {
    Uri? requestedUri;
    final repository = _repository((request) async {
      requestedUri = request.url;
      return http.Response(_offersResponse, 200);
    });

    final offers = await repository.getOffers();

    expect(requestedUri?.path, '/api/v1/delivery-offers');
    expect(requestedUri?.queryParameters['status'], 'PENDING');
    expect(offers.single.status, OfferStatus.pending);
  });

  test('aceptación envía Idempotency-Key y mapea Delivery', () async {
    String? receivedKey;
    final repository = _repository((request) async {
      receivedKey = request.headers['Idempotency-Key'];
      expect(request.url.path, '/api/v1/delivery-offers/offer-001/accept');
      return http.Response(_deliveryResponse, 200);
    });

    final delivery = await repository.acceptOffer(
      offerId: 'offer-001',
      idempotencyKey: 'key-001',
    );

    expect(receivedKey, 'key-001');
    expect(delivery.status, DeliveryStatus.assigned);
  });
}

DeliveryRepositoryImpl _repository(
  Future<http.Response> Function(http.Request) handler,
) {
  final apiClient = ApiClient(
    baseUrl: 'https://example.test',
    client: MockClient(handler),
    tokenStore: _TokenStore(),
  );
  return DeliveryRepositoryImpl(DeliveryRemoteDataSource(apiClient));
}

class _TokenStore implements TokenStore {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> read() async => 'token';

  @override
  Future<void> save(String token, {bool persist = true}) async {}
}

const _offersResponse = '''
{"items":[{"id":"offer-001","orderId":"order-001","pickup":{"label":"Cafetería Central","building":"F","latitude":-12.08,"longitude":-76.97},"dropoff":{"label":"Aula V-305","building":"V","latitude":-12.09,"longitude":-76.98},"distanceMeters":620,"estimatedMinutes":9,"compensation":{"amount":3.5,"currency":"PEN"},"status":"PENDING","expiresAt":"2026-12-02T12:00:00-05:00"}],"total":1}
''';

const _deliveryResponse = '''
{"id":"delivery-001","orderId":"order-001","courierId":"courier-001","status":"ASIGNADO","pickup":{"label":"Cafetería Central","building":"F","latitude":-12.08,"longitude":-76.97},"dropoff":{"label":"Aula V-305","building":"V","latitude":-12.09,"longitude":-76.98},"assignedAt":"2026-12-02T12:00:00-05:00","updatedAt":"2026-12-02T12:00:00-05:00"}
''';
