import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ulimaespress/core/network/api_exception.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/courier/domain/models/courier_profile.dart';
import 'package:ulimaespress/features/courier/domain/repositories/courier_repository.dart';
import 'package:ulimaespress/features/courier/presentation/courier_home_page.dart';
import 'package:ulimaespress/features/courier/presentation/courier_home_view_model.dart';
import 'package:ulimaespress/features/delivery/domain/models/delivery_models.dart';
import 'package:ulimaespress/features/delivery/domain/repositories/delivery_repository.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_offers_view_model.dart';

/// ESC-REP-USAB-01: from Repartir, a courier reviews and accepts an offer in
/// at most three taps (here offers are already visible: two taps).
void main() {
  group('ESC-REP-USAB-01 rondas', _roundTests);
  testWidgets('oferta vigente: Aceptar y Confirmar, 2 toques', (tester) async {
    final flow = await _Flow.start(
      tester,
      expiresIn: const Duration(minutes: 2),
    );

    expect(find.text('Vence en 02:00'), findsOneWidget);
    expect(find.text('Edificio F · Cafetería Central'), findsOneWidget);
    expect(find.text('Pabellón V · Aula V-305'), findsOneWidget);
    expect(find.text('620 m · 9 min'), findsOneWidget);
    expect(find.text('PEN 3.50'), findsOneWidget);
    // Respuesta sin roundNumber: la tarjeta de siempre, sin ronda inventada.
    expect(find.textContaining('Ronda'), findsNothing);

    await flow.tap(find.byKey(const Key('accept-offer-1')));
    expect(find.byKey(const Key('acceptOfferDialog')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('acceptOfferDialog')),
        matching: find.text('Vence en 02:00'),
      ),
      findsOneWidget,
    );
    await flow.tap(find.byKey(const Key('confirmAcceptOffer')));

    expect(flow.deliveries.acceptCalls, 1);
    expect(flow.openedDelivery, isTrue);
    expect(flow.taps, lessThanOrEqualTo(3));
    expect(flow.taps, 2);
    await flow.close();
  });

  testWidgets('la cuenta avanza y no se reinicia con la actualización', (
    tester,
  ) async {
    final flow = await _Flow.start(
      tester,
      expiresIn: const Duration(seconds: 75),
    );
    expect(find.text('Vence en 01:15'), findsOneWidget);

    await flow.advance(const Duration(seconds: 12)); // incluye un refresco
    expect(flow.deliveries.loadCalls, greaterThanOrEqualTo(2));
    expect(find.text('Vence en 01:03'), findsOneWidget);
    await flow.close();
  });

  testWidgets('oferta vencida: se ve como tal y no envía la aceptación', (
    tester,
  ) async {
    final flow = await _Flow.start(
      tester,
      expiresIn: const Duration(seconds: 2),
    );

    await flow.advance(const Duration(seconds: 3));
    expect(find.text('Oferta vencida'), findsOneWidget);

    await flow.tap(find.byKey(const Key('accept-offer-1')));
    await flow.tap(find.byKey(const Key('reject-offer-1')));
    expect(find.byKey(const Key('acceptOfferDialog')), findsNothing);
    expect(flow.deliveries.acceptCalls, 0);
    expect(flow.deliveries.rejectCalls, 0);

    // El backend ya no la lista: sigue visible unos segundos y luego se va.
    flow.deliveries.offers = const [];
    await flow.advance(const Duration(seconds: 2));
    expect(find.text('Oferta vencida'), findsOneWidget);
    await flow.advance(const Duration(seconds: 10));
    expect(find.byKey(const Key('offer-offer-1')), findsNothing);
    expect(
      find.text('No hay ofertas disponibles en este momento.'),
      findsOneWidget,
    );
    await flow.close();
  });

  testWidgets('vence con la confirmación abierta: no se puede confirmar', (
    tester,
  ) async {
    final flow = await _Flow.start(
      tester,
      expiresIn: const Duration(seconds: 3),
    );

    await flow.tap(find.byKey(const Key('accept-offer-1')));
    expect(_confirmEnabled(tester), isTrue);

    await flow.advance(const Duration(seconds: 4));
    final dialog = find.byKey(const Key('acceptOfferDialog'));
    expect(
      find.descendant(of: dialog, matching: find.text('Oferta vencida')),
      findsOneWidget,
    );
    expect(_confirmEnabled(tester), isFalse);

    await flow.tap(find.byKey(const Key('confirmAcceptOffer')));
    expect(flow.deliveries.acceptCalls, 0);
    expect(dialog, findsOneWidget);

    await flow.tap(find.byKey(const Key('cancelAcceptOffer')));
    expect(dialog, findsNothing);
    expect(flow.openedDelivery, isFalse);
    await flow.close();
  });

  testWidgets('vence durante la solicitud: 409 OFFER_EXPIRED no navega', (
    tester,
  ) async {
    final flow = await _Flow.start(
      tester,
      expiresIn: const Duration(seconds: 30),
    );
    flow.deliveries.acceptError = const ApiException(
      message: 'La oportunidad de entrega expiro.',
      statusCode: 409,
      code: 'OFFER_EXPIRED',
    );

    await flow.tap(find.byKey(const Key('accept-offer-1')));
    await flow.tap(find.byKey(const Key('confirmAcceptOffer')));

    expect(flow.deliveries.acceptCalls, 1);
    expect(flow.openedDelivery, isFalse);
    expect(
      find.text('Oferta vencida. Ya no se puede aceptar.'),
      findsOneWidget,
    );
    final card = find.byKey(const Key('offer-offer-1'));
    expect(
      find.descendant(of: card, matching: find.text('Oferta vencida')),
      findsOneWidget,
    );
    await flow.close();
  });
}

void _roundTests() {
  testWidgets('rondas: la Ronda 1 vence con la confirmación abierta y sigue '
      'bloqueada aunque llegue la Ronda 2', (tester) async {
    final flow = await _Flow.start(
      tester,
      initialOffers: (now) => [_round(1, now.add(const Duration(seconds: 3)))],
    );
    expect(_inCard('offer-r1', 'Ronda 1'), findsOneWidget);
    expect(_inCard('offer-r1', 'Pedido #43B359'), findsOneWidget);
    expect(_inCard('offer-r1', 'Vence en 00:03'), findsOneWidget);

    await flow.tap(find.byKey(const Key('accept-offer-r1')));
    final dialog = find.byKey(const Key('acceptOfferDialog'));
    expect(
      find.descendant(of: dialog, matching: find.text('Ronda 1')),
      findsOneWidget,
    );
    expect(_confirmEnabled(tester), isTrue);

    await flow.advance(const Duration(seconds: 4));
    expect(
      find.descendant(of: dialog, matching: find.text('Oferta vencida')),
      findsOneWidget,
    );
    expect(_confirmEnabled(tester), isFalse);

    // El backend publica la Ronda 2 del mismo pedido; la llevan las
    // actualizaciones periódicas mientras el diálogo sigue abierto.
    flow.deliveries.offers = [
      _round(2, flow.now.add(const Duration(seconds: 67))),
    ];
    await flow.advance(const Duration(seconds: 7));
    expect(flow.deliveries.loadCalls, greaterThanOrEqualTo(2));
    expect(_confirmEnabled(tester), isFalse);
    await flow.tap(find.byKey(const Key('confirmAcceptOffer')));
    expect(flow.deliveries.acceptedOfferIds, isEmpty);

    await flow.tap(find.byKey(const Key('cancelAcceptOffer')));
    expect(_inCard('offer-r2', 'Ronda 2'), findsOneWidget);
    expect(_inCard('offer-r2', 'Pedido #43B359'), findsOneWidget);
    expect(_inCard('offer-r2', 'Vence en 01:00'), findsOneWidget);

    await flow.tap(find.byKey(const Key('accept-offer-r2')));
    await flow.tap(find.byKey(const Key('confirmAcceptOffer')));
    expect(flow.deliveries.acceptedOfferIds, ['offer-r2']);
    expect(flow.openedDelivery, isTrue);
    await flow.close();
  });

  testWidgets('rondas: deslizar para actualizar trae la Ronda 2 con un '
      'contador nuevo', (tester) async {
    final flow = await _Flow.start(
      tester,
      initialOffers: (now) => [_round(1, now.add(const Duration(seconds: 2)))],
    );
    await flow.advance(const Duration(seconds: 3));
    expect(_inCard('offer-r1', 'Oferta vencida'), findsOneWidget);

    flow.deliveries.offers = [
      _round(2, flow.now.add(const Duration(minutes: 2))),
    ];
    final loadsBefore = flow.deliveries.loadCalls;
    // Gesto de deslizar para actualizar desde el inicio de la lista.
    final gesture = await tester.startGesture(
      tester.getTopLeft(find.byType(ListView).first) + const Offset(200, 20),
    );
    // RefreshIndicator se arma tras arrastrar ~25 % del alto (pantalla de
    // prueba de 4000 px).
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(0, 80));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(flow.deliveries.loadCalls, loadsBefore + 1);

    // Las dos tarjetas conviven unos segundos: la vencida y la nueva.
    expect(_inCard('offer-r1', 'Oferta vencida'), findsOneWidget);
    expect(_inCard('offer-r2', 'Vence en 02:00'), findsOneWidget);
    expect(_inCard('offer-r2', 'Pedido #43B359'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('accept-offer-r1')))
          .onPressed,
      isNull,
    );

    await flow.tap(find.byKey(const Key('accept-offer-r2')));
    await flow.tap(find.byKey(const Key('confirmAcceptOffer')));
    expect(flow.deliveries.acceptedOfferIds, ['offer-r2']);
    expect(flow.openedDelivery, isTrue);
    expect(flow.taps, 2);
    await flow.close();
  });
}

bool _confirmEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(find.byKey(const Key('confirmAcceptOffer')))
        .onPressed !=
    null;

class _Flow {
  _Flow._(this.tester, this.deliveries);

  final WidgetTester tester;
  final _Deliveries deliveries;
  late final DeliveryOffersViewModel offers;
  late final CourierHomeViewModel courier;
  DateTime now = DateTime.utc(2026, 12, 10, 21);
  bool openedDelivery = false;
  int taps = 0;

  static Future<_Flow> start(
    WidgetTester tester, {
    Duration expiresIn = const Duration(minutes: 2),
    List<DeliveryOffer> Function(DateTime now)? initialOffers,
  }) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final flow = _Flow._(tester, _Deliveries());
    flow.deliveries.offers =
        initialOffers?.call(flow.now) ?? [_offer(flow.now.add(expiresIn))];
    flow.offers = DeliveryOffersViewModel(flow.deliveries, now: () => flow.now);
    flow.courier = CourierHomeViewModel(_Couriers());
    addTearDown(flow.offers.dispose);
    addTearDown(flow.courier.dispose);
    await flow.courier.load();

    await tester.pumpWidget(
      MaterialApp(
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: flow.courier),
            ChangeNotifierProvider.value(value: flow.offers),
          ],
          child: CourierHomePage(
            user: const AuthUser(
              id: 'user-1',
              fullName: 'Alex Mocaico',
              email: 'alex@aloe.ulima.edu.pe',
              roles: ['COURIER'],
            ),
            onModeChanged: (_) {},
            onOpenDelivery: () => flow.openedDelivery = true,
            onLogout: () async {},
          ),
        ),
      ),
    );
    await tester.pump(); // startPolling + primera carga
    await tester.pump();
    return flow;
  }

  Future<void> tap(Finder finder) async {
    taps++;
    await tester.tap(finder, warnIfMissed: false);
    await tester.pumpAndSettle();
  }

  /// Moves the clock second by second so the countdown ticker runs.
  Future<void> advance(Duration duration) async {
    for (var i = 0; i < duration.inSeconds; i++) {
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
  }
}

DeliveryOffer _offer(DateTime expiresAt) => DeliveryOffer(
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
  expiresAt: expiresAt,
);

const _orderId = 'ord-43b359df-1f52-4937-943c-ec9b76dad52b';
const _deliveryId = 'delivery-daef1321-a2dd-4209-9008-079c9ec3e2e8';

/// Same order and delivery in every round; new offerId and expiresAt.
DeliveryOffer _round(int round, DateTime expiresAt) => DeliveryOffer(
  id: 'offer-r$round',
  orderId: _orderId,
  deliveryId: _deliveryId,
  roundNumber: round,
  pickup: _offer(expiresAt).pickup,
  dropoff: _offer(expiresAt).dropoff,
  distanceMeters: 620,
  estimatedMinutes: 9,
  compensation: const Money(amount: 3.5, currency: 'PEN'),
  status: OfferStatus.pending,
  expiresAt: expiresAt,
);

Finder _inCard(String offerId, String text) => find.descendant(
  of: find.byKey(Key('offer-$offerId')),
  matching: find.text(text),
);

class _Couriers implements CourierRepository {
  @override
  Future<CourierProfile> getProfile() async => const CourierProfile(
    id: 'courier-1',
    userId: 'user-1',
    fullName: 'Alex Mocaico',
    enabled: true,
    availability: AvailabilityStatus.available,
    locationConsent: true,
  );

  @override
  Future<CourierProfile> updateAvailability({
    required CourierProfile currentProfile,
    required AvailabilityStatus availability,
    required bool locationConsent,
  }) async => currentProfile;
}

class _Deliveries implements DeliveryRepository {
  List<DeliveryOffer> offers = const [];
  ApiException? acceptError;
  int loadCalls = 0;
  int acceptCalls = 0;
  int rejectCalls = 0;
  final acceptedOfferIds = <String>[];

  @override
  Future<List<DeliveryOffer>> getOffers() async {
    loadCalls++;
    return offers;
  }

  @override
  Future<Delivery> acceptOffer({
    required String offerId,
    required String idempotencyKey,
  }) async {
    acceptCalls++;
    acceptedOfferIds.add(offerId);
    if (acceptError != null) throw acceptError!;
    return Delivery(
      id: 'delivery-1',
      orderId: 'order-1',
      courierId: 'courier-1',
      status: DeliveryStatus.assigned,
      pickup: offers.first.pickup,
      dropoff: offers.first.dropoff,
      assignedAt: DateTime.utc(2026, 12, 10, 21),
      updatedAt: DateTime.utc(2026, 12, 10, 21),
    );
  }

  @override
  Future<void> rejectOffer(String offerId) async => rejectCalls++;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
