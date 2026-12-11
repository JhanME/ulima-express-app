import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/core/network/api_exception.dart';
import 'package:ulimaespress/core/presentation/view_state.dart';
import 'package:ulimaespress/features/delivery/domain/models/delivery_models.dart';
import 'package:ulimaespress/features/delivery/domain/repositories/delivery_repository.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_offers_view_model.dart';

void main() {
  test(
    'oculta ofertas no pendientes y vencidas hace más de la gracia',
    () async {
      final now = DateTime.utc(2026, 12, 2);
      final vm = DeliveryOffersViewModel(
        _Repository(
          offers: [
            _offer(
              id: 'old',
              expiresAt: now.subtract(const Duration(seconds: 10)),
            ),
            _offer(
              id: 'just',
              expiresAt: now.subtract(const Duration(seconds: 1)),
            ),
            _offer(id: 'taken', status: OfferStatus.accepted),
            _offer(id: 'valid', expiresAt: now.add(const Duration(minutes: 1))),
          ],
        ),
        now: () => now,
      );
      addTearDown(vm.dispose);
      await vm.load();
      expect(vm.offers.map((offer) => offer.id), ['just', 'valid']);
      expect(vm.isExpired(vm.offerById('just')!), isTrue);
      expect(vm.isExpired(vm.offerById('valid')!), isFalse);
    },
  );

  test('ESC-REP-USAB-01: la cuenta sale de expiresAt y no se reinicia al '
      'actualizar', () async {
    var now = DateTime.utc(2026, 12, 2, 12);
    final expiresAt = now.add(const Duration(seconds: 90));
    final repository = _Repository(
      offers: [_offer(id: 'offer-1', expiresAt: expiresAt)],
    );
    final vm = DeliveryOffersViewModel(repository, now: () => now);
    addTearDown(vm.dispose);

    await vm.load();
    expect(vm.remaining(vm.offers.single), const Duration(seconds: 90));

    now = now.add(const Duration(seconds: 30));
    await vm.load();
    expect(repository.loadCalls, 2);
    expect(vm.remaining(vm.offers.single), const Duration(seconds: 60));
  });

  test('ESC-REP-USAB-01: si el backend retira la oferta vencida, sigue '
      'visible unos segundos como vencida', () async {
    var now = DateTime.utc(2026, 12, 2, 12);
    final repository = _Repository(
      offers: [
        _offer(id: 'offer-1', expiresAt: now.add(const Duration(seconds: 2))),
      ],
    );
    final vm = DeliveryOffersViewModel(repository, now: () => now);
    addTearDown(vm.dispose);
    await vm.load();

    now = now.add(const Duration(seconds: 3));
    repository.offers = const [];
    await vm.load();
    expect(vm.offers.single.id, 'offer-1');
    expect(vm.isExpired(vm.offers.single), isTrue);

    now = now.add(DeliveryOffersViewModel.expiredGrace);
    expect(vm.offers, isEmpty);
  });

  test('ESC-REP-USAB-01: una oferta vencida no envía la aceptación', () async {
    var now = DateTime.utc(2026, 12, 2, 12);
    final repository = _Repository(
      offers: [
        _offer(id: 'offer-1', expiresAt: now.add(const Duration(seconds: 5))),
      ],
    );
    final vm = DeliveryOffersViewModel(repository, now: () => now);
    addTearDown(vm.dispose);
    await vm.load();

    now = now.add(const Duration(seconds: 5));
    expect(await vm.accept('offer-1'), isNull);
    expect(repository.acceptCalls, 0);
    expect(vm.message, contains('Oferta vencida'));
    expect(vm.activeDelivery, isNull);
  });

  test('ESC-REP-USAB-01: 409 OFFER_EXPIRED durante la solicitud muestra la '
      'oferta vencida y no asigna', () async {
    final now = DateTime.utc(2026, 12, 2, 12);
    final repository = _Repository(
      offers: [
        _offer(id: 'offer-1', expiresAt: now.add(const Duration(seconds: 1))),
      ],
      acceptError: const ApiException(
        message: 'La oportunidad de entrega expiro.',
        statusCode: 409,
        code: 'OFFER_EXPIRED',
      ),
    );
    final vm = DeliveryOffersViewModel(repository, now: () => now);
    addTearDown(vm.dispose);
    await vm.load();

    expect(await vm.accept('offer-1'), isNull);
    expect(repository.acceptCalls, 1);
    expect(vm.activeDelivery, isNull);
    expect(vm.errorMessage, isNull);
    expect(vm.message, contains('Oferta vencida'));
    expect(vm.isExpired(vm.offerById('offer-1')!), isTrue);
  });

  testWidgets('detiene el polling al destruir el ViewModel', (tester) async {
    final repository = _Repository();
    final vm = DeliveryOffersViewModel(repository);
    vm.startPolling();
    await tester.pump();
    expect(repository.loadCalls, 1);
    await tester.pump(const Duration(seconds: 10));
    expect(repository.loadCalls, 2);
    vm.dispose();
    await tester.pump(const Duration(seconds: 30));
    expect(repository.loadCalls, 2);
  });

  test('carga ofertas con estado success', () async {
    final viewModel = DeliveryOffersViewModel(_Repository(offers: [_offer()]));

    await viewModel.load();

    expect(viewModel.state, ViewState.success);
    expect(viewModel.offers, hasLength(1));
  });

  test('carga vacía termina en empty', () async {
    final viewModel = DeliveryOffersViewModel(_Repository());

    await viewModel.load();

    expect(viewModel.state, ViewState.empty);
  });

  for (final status in [401, 403]) {
    test('$status notifica sesión inválida', () async {
      int? notifiedStatus;
      final viewModel = DeliveryOffersViewModel(
        _Repository(
          loadError: ApiException(message: 'denied', statusCode: status),
        ),
        onSessionInvalid: (value) async => notifiedStatus = value,
      );

      await viewModel.load();

      expect(notifiedStatus, status);
    });
  }

  test('200 confirma asignación y conserva Idempotency-Key', () async {
    final repository = _Repository(offers: [_offer()]);
    final viewModel = DeliveryOffersViewModel(
      repository,
      idempotencyKeyFactory: () => 'idempotency-test',
    );
    await viewModel.load();

    final delivery = await viewModel.accept('offer-1');

    expect(delivery?.status, DeliveryStatus.assigned);
    expect(viewModel.activeDelivery?.id, 'delivery-1');
    expect(repository.receivedIdempotencyKey, 'idempotency-test');
    expect(viewModel.offers, isEmpty);
  });

  test(
    '409 OFFER_ALREADY_ASSIGNED retira la oferta y explica conflicto',
    () async {
      final repository = _Repository(
        offers: [_offer()],
        acceptError: const ApiException(
          message: 'assigned',
          statusCode: 409,
          code: 'OFFER_ALREADY_ASSIGNED',
        ),
      );
      final viewModel = DeliveryOffersViewModel(repository);
      await viewModel.load();

      final delivery = await viewModel.accept('offer-1');

      expect(delivery, isNull);
      expect(viewModel.offers, isEmpty);
      expect(viewModel.message, contains('Otro repartidor'));
      expect(repository.loadCalls, 2);
    },
  );

  test('timeout en la primera carga muestra reconexión, no error', () async {
    final viewModel = DeliveryOffersViewModel(
      _Repository(
        loadError: const ApiException(message: 'timeout', code: 'TIMEOUT'),
      ),
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();

    expect(viewModel.state, ViewState.loading);
    expect(viewModel.reconnecting, isTrue);
    expect(viewModel.errorMessage, isNull);
  });

  testWidgets('502 del polling conserva ofertas y reintenta solo', (
    tester,
  ) async {
    final repository = _Repository(offers: [_offer()]);
    final vm = DeliveryOffersViewModel(repository);
    vm.startPolling();
    await tester.pump();
    expect(vm.offers, hasLength(1));

    repository.loadError = const ApiException(
      message: 'gateway',
      statusCode: 502,
      code: ApiException.gatewayUnavailable,
    );
    await tester.pump(const Duration(seconds: 10));
    expect(repository.loadCalls, 2);
    expect(vm.reconnecting, isTrue);
    expect(vm.state, ViewState.success);
    expect(vm.offers, hasLength(1));
    expect(vm.errorMessage, isNull);

    repository.loadError = null;
    await tester.pump(const Duration(seconds: 3));
    expect(repository.loadCalls, 3);
    expect(vm.reconnecting, isFalse);
    expect(vm.offers, hasLength(1));

    vm.dispose();
    await tester.pump(const Duration(seconds: 30));
    expect(repository.loadCalls, 3);
  });

  test(
    'aceptar tras un fallo transitorio reutiliza la Idempotency-Key',
    () async {
      var keys = 0;
      final repository = _Repository(
        offers: [_offer()],
        acceptError: const ApiException(
          message: 'gateway',
          statusCode: 504,
          code: ApiException.gatewayUnavailable,
        ),
      );
      final viewModel = DeliveryOffersViewModel(
        repository,
        idempotencyKeyFactory: () => 'key-${++keys}',
      );
      addTearDown(viewModel.dispose);
      await viewModel.load();

      expect(await viewModel.accept('offer-1'), isNull);
      expect(viewModel.errorMessage, contains('reconectando'));
      expect(repository.receivedIdempotencyKey, 'key-1');

      repository.acceptError = null;
      expect(await viewModel.accept('offer-1'), isNotNull);
      expect(repository.receivedIdempotencyKey, 'key-1');
      expect(keys, 1);
    },
  );

  test('429 muestra límite de solicitudes', () async {
    final viewModel = DeliveryOffersViewModel(
      _Repository(
        loadError: const ApiException(message: 'rate', statusCode: 429),
      ),
    );

    await viewModel.load();

    expect(viewModel.errorMessage, contains('demasiadas solicitudes'));
  });

  test('500 muestra error del servicio', () async {
    final viewModel = DeliveryOffersViewModel(
      _Repository(
        loadError: const ApiException(message: 'server', statusCode: 500),
      ),
    );

    await viewModel.load();

    expect(viewModel.state, ViewState.error);
    expect(viewModel.errorMessage, contains('servicio tuvo un problema'));
  });

  test('doble pulsación produce una sola aceptación local', () async {
    final completer = Completer<Delivery>();
    final repository = _Repository(
      offers: [_offer()],
      acceptCompleter: completer,
    );
    final viewModel = DeliveryOffersViewModel(repository);
    await viewModel.load();

    final first = viewModel.accept('offer-1');
    final second = viewModel.accept('offer-1');
    completer.complete(_delivery());
    await Future.wait([first, second]);

    expect(repository.acceptCalls, 1);
  });
}

DeliveryOffer _offer({
  String id = 'offer-1',
  DateTime? expiresAt,
  OfferStatus status = OfferStatus.pending,
}) => DeliveryOffer(
  id: id,
  orderId: 'order-1',
  pickup: _place('Cafetería Central'),
  dropoff: _place('Aula V-305'),
  distanceMeters: 620,
  estimatedMinutes: 9,
  compensation: const Money(amount: 3.5, currency: 'PEN'),
  status: status,
  expiresAt: expiresAt ?? DateTime.now().add(const Duration(minutes: 5)),
);

Delivery _delivery() => Delivery(
  id: 'delivery-1',
  orderId: 'order-1',
  courierId: 'courier-1',
  status: DeliveryStatus.assigned,
  pickup: _place('Cafetería Central'),
  dropoff: _place('Aula V-305'),
  assignedAt: DateTime(2026, 12, 2),
  updatedAt: DateTime(2026, 12, 2),
);

DeliveryPlace _place(String label) => DeliveryPlace(
  label: label,
  building: 'Edificio F',
  latitude: -12.08,
  longitude: -76.97,
);

class _Repository implements DeliveryRepository {
  _Repository({
    this.offers = const [],
    this.loadError,
    this.acceptError,
    this.acceptCompleter,
  });

  List<DeliveryOffer> offers;
  ApiException? loadError;
  ApiException? acceptError;
  final Completer<Delivery>? acceptCompleter;
  String? receivedIdempotencyKey;
  int acceptCalls = 0;
  int loadCalls = 0;

  @override
  Future<List<DeliveryOffer>> getOffers() async {
    loadCalls++;
    if (loadError != null) throw loadError!;
    return offers;
  }

  @override
  Future<Delivery> acceptOffer({
    required String offerId,
    required String idempotencyKey,
  }) async {
    acceptCalls++;
    receivedIdempotencyKey = idempotencyKey;
    if (acceptError != null) throw acceptError!;
    if (acceptCompleter != null) return acceptCompleter!.future;
    return _delivery();
  }

  @override
  Future<void> rejectOffer(String offerId) async {}

  @override
  Future<DeliveryActionResult> abandonDelivery({
    required String deliveryId,
    required AbandonmentReason reason,
    String? notes,
  }) => throw UnimplementedError();

  @override
  Future<Delivery> confirmDelivery(String deliveryId, String otp) =>
      throw UnimplementedError();

  @override
  Future<Delivery> getDelivery(String deliveryId) => throw UnimplementedError();

  @override
  Future<DeliveryTracking> getTracking(String deliveryId) =>
      throw UnimplementedError();

  @override
  Future<Delivery> markPickedUp(String deliveryId) =>
      throw UnimplementedError();

  @override
  Future<IncidentResult> reportIncident({
    required String deliveryId,
    required IncidentType type,
    required String description,
    List<String> evidenceUrls = const [],
  }) => throw UnimplementedError();

  @override
  Future<Delivery> startTrip(String deliveryId) => throw UnimplementedError();
}
