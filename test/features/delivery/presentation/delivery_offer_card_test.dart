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
            remaining: const Duration(minutes: 2, seconds: 5),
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

  testWidgets('ESC-REP-USAB-01: muestra la cuenta y datos esenciales', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeliveryOfferCard(
            offer: _offer(),
            remaining: const Duration(minutes: 2, seconds: 5),
            isProcessing: false,
            onAccept: () {},
            onReject: () {},
          ),
        ),
      ),
    );

    expect(find.text('Vence en 02:05'), findsOneWidget);
    expect(find.text('Edificio F · Cafetería Central'), findsOneWidget);
    expect(find.text('Pabellón V · Aula V-305'), findsOneWidget);
    expect(find.text('620 m · 9 min'), findsOneWidget);
    expect(find.text('PEN 3.50'), findsOneWidget);
  });

  testWidgets('ESC-REP-USAB-01: oferta vencida deshabilita las acciones', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeliveryOfferCard(
            offer: _offer(),
            remaining: Duration.zero,
            isProcessing: false,
            onAccept: () => taps++,
            onReject: () => taps++,
          ),
        ),
      ),
    );

    expect(find.text('Oferta vencida'), findsOneWidget);
    expect(find.textContaining('Vence en'), findsNothing);
    await tester.tap(find.byKey(const Key('accept-offer-1')));
    await tester.tap(find.byKey(const Key('reject-offer-1')));
    expect(taps, 0);
  });

  testWidgets('rondas: sin roundNumber no muestra ronda ni la inventa', (
    tester,
  ) async {
    await tester.pumpWidget(_card(_offer()));
    expect(find.textContaining('Ronda'), findsNothing);
    expect(find.byKey(const Key('round-offer-1')), findsNothing);
  });

  testWidgets('rondas: muestra «Ronda 2» con la referencia del pedido', (
    tester,
  ) async {
    await tester.pumpWidget(_card(_offer(roundNumber: 2)));
    expect(find.text('Ronda 2'), findsOneWidget);
    expect(find.text('Pedido #43B359'), findsOneWidget);
  });

  test('formatCountdown redondea hacia arriba y nunca es negativo', () {
    expect(formatCountdown(const Duration(minutes: 1, seconds: 59)), '01:59');
    expect(formatCountdown(const Duration(milliseconds: 400)), '00:01');
    expect(formatCountdown(Duration.zero), '00:00');
    expect(formatCountdown(const Duration(seconds: -3)), '00:00');
  });
}

Widget _card(DeliveryOffer offer) => MaterialApp(
  home: Scaffold(
    body: DeliveryOfferCard(
      offer: offer,
      remaining: const Duration(minutes: 1),
      isProcessing: false,
      onAccept: () {},
      onReject: () {},
    ),
  ),
);

DeliveryOffer _offer({int? roundNumber}) => DeliveryOffer(
  id: 'offer-1',
  orderId: 'ord-43b359df-1f52-4937-943c-ec9b76dad52b',
  roundNumber: roundNumber,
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
