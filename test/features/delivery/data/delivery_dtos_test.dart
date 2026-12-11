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

  test('ESC-REP-TRAZ-01: el evento incluye actor y hora del servidor', () {
    final tracking = TrackingResponseDto.fromJson({
      'deliveryId': 'delivery-001',
      'status': 'EN_CAMINO',
      'events': [
        {
          'status': 'EN_CAMINO',
          'occurredAt': '2026-12-10T21:05:00Z',
          'label': 'Traslado iniciado',
          'actorLabel': 'Tú (repartidor)',
        },
      ],
    }).toDomain();

    final event = tracking.events.single;
    expect(event.status, DeliveryStatus.inTransit);
    expect(event.actorLabel, 'Tú (repartidor)');
    expect(event.occurredAt, DateTime.utc(2026, 12, 10, 21, 5));
  });

  test('ESC-REP-TRAZ-01: respuestas antiguas sin actorLabel siguen siendo '
      'válidas', () {
    final tracking = TrackingResponseDto.fromJson({
      'deliveryId': 'delivery-001',
      'status': 'RECOGIDO',
      'events': [
        {
          'status': 'ASIGNADO',
          'occurredAt': '2026-12-10T20:00:00Z',
          'label': 'Repartidor asignado',
        },
        {
          'status': 'RECOGIDO',
          'occurredAt': '2026-12-10T20:30:00Z',
          'label': 'Pedido recogido',
          'actorLabel': null,
        },
        {
          'status': 'RECOGIDO',
          'occurredAt': '2026-12-10T20:31:00Z',
          'label': 'Pedido recogido',
          'actorLabel': '  ',
        },
      ],
    }).toDomain();

    expect(
      tracking.events.map((event) => event.actorLabel),
      everyElement(isNull),
    );
  });

  test('rondas: lee roundNumber y deliveryId opcionales', () {
    final offer = DeliveryOfferDto.fromJson({
      ..._offerJson(),
      'id': 'offer-r2',
      'deliveryId': 'delivery-001',
      'roundNumber': 2,
    }).toDomain();

    expect(offer.id, 'offer-r2');
    expect(offer.roundNumber, 2);
    expect(offer.deliveryId, 'delivery-001');
  });

  test('rondas: respuesta sin roundNumber se mantiene sin número', () {
    final offer = DeliveryOfferDto.fromJson(_offerJson()).toDomain();
    expect(offer.roundNumber, isNull);
    expect(offer.deliveryId, isNull);

    for (final invalid in [null, 0, -1, 1.5, '2']) {
      final parsed = DeliveryOfferDto.fromJson({
        ..._offerJson(),
        'roundNumber': invalid,
      }).toDomain();
      expect(parsed.roundNumber, isNull, reason: '$invalid');
    }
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
