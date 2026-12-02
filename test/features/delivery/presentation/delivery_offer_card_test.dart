import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/features/delivery/domain/models/delivery_models.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_offer_card.dart';

void main() {
  testWidgets('oferta muestra ruta, compensación y acciones', (tester) async {
    var accepted = false;
    var rejected = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeliveryOfferCard(
            offer: _offer(),
            isProcessing: false,
            onAccept: () => accepted = true,
            onReject: () => rejected = true,
          ),
        ),
      ),
    );

    expect(find.text('Cafetería Central'), findsOneWidget);
    expect(find.text('PEN 3.50'), findsOneWidget);
    expect(find.textContaining('620 m'), findsOneWidget);

    await tester.tap(find.byKey(const Key('accept-offer-1')));
    await tester.tap(find.byKey(const Key('reject-offer-1')));

    expect(accepted, isTrue);
    expect(rejected, isTrue);
  });
}

DeliveryOffer _offer() => DeliveryOffer(
  id: 'offer-1',
  orderId: 'order-1',
  pickup: const DeliveryPlace(
    label: 'Cafetería Central',
    building: 'Edificio F',
    latitude: -12.08,
    longitude: -76.97,
  ),
  dropoff: const DeliveryPlace(
    label: 'Aula V-305',
    building: 'Pabellón V',
    latitude: -12.09,
    longitude: -76.98,
  ),
  distanceMeters: 620,
  estimatedMinutes: 9,
  compensation: const Money(amount: 3.5, currency: 'PEN'),
  status: OfferStatus.pending,
  expiresAt: DateTime(2026, 12, 2),
);
