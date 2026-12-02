import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/features/delivery/data/dtos/delivery_dtos.dart';
import 'package:ulimaespress/features/delivery/domain/models/delivery_models.dart';

void main() {
  test('mapea oferta canónica al dominio', () {
    final dto = DeliveryOfferDto.fromJson(_offerJson());

    final offer = dto.toDomain();

    expect(offer.id, 'offer-001');
    expect(offer.status, OfferStatus.pending);
    expect(offer.compensation.amount, 3.5);
    expect(offer.dropoff.label, 'Aula V-305');
  });

  test('mapea entrega asignada al dominio', () {
    final dto = DeliveryDto.fromJson(_deliveryJson());

    final delivery = dto.toDomain();

    expect(delivery.id, 'delivery-001');
    expect(delivery.status, DeliveryStatus.assigned);
    expect(delivery.courierId, 'courier-001');
  });
}

Map<String, dynamic> _offerJson() => {
  'id': 'offer-001',
  'orderId': 'order-001',
  'pickup': _placeJson('Cafetería Central'),
  'dropoff': _placeJson('Aula V-305'),
  'distanceMeters': 620,
  'estimatedMinutes': 9,
  'compensation': {'amount': 3.5, 'currency': 'PEN'},
  'status': 'PENDING',
  'expiresAt': '2026-12-02T12:00:00-05:00',
};

Map<String, dynamic> _deliveryJson() => {
  'id': 'delivery-001',
  'orderId': 'order-001',
  'courierId': 'courier-001',
  'status': 'ASIGNADO',
  'pickup': _placeJson('Cafetería Central'),
  'dropoff': _placeJson('Aula V-305'),
  'assignedAt': '2026-12-02T12:00:00-05:00',
  'updatedAt': '2026-12-02T12:00:00-05:00',
};

Map<String, dynamic> _placeJson(String label) => {
  'label': label,
  'building': 'Edificio F',
  'latitude': -12.08,
  'longitude': -76.97,
};
