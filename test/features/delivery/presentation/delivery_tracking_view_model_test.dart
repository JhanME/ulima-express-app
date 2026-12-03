import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ulimaespress/core/presentation/view_state.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/delivery/domain/models/delivery_models.dart';
import 'package:ulimaespress/features/delivery/domain/repositories/delivery_repository.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_tracking_page.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_tracking_view_model.dart';

void main() {
  testWidgets('confirmar OTP cierra el diálogo sin errores de Flutter', (
    tester,
  ) async {
    final repository = _Repository();
    final viewModel = DeliveryTrackingViewModel(repository);
    addTearDown(viewModel.dispose);
    await viewModel.attach(_delivery(DeliveryStatus.inTransit));
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider.value(
          value: viewModel,
          child: DeliveryTrackingPage(
            user: const AuthUser(
              id: 'courier',
              fullName: 'Jhan Mocaico',
              email: 'courier@example.test',
              roles: ['COURIER'],
            ),
            onLogout: () async {},
            onBack: () {},
            onModeChanged: (_) {},
            onFinished: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('confirmOtpButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otpField')), '135790');
    await tester.tap(find.text('Confirmar'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(repository.receivedOtp, '135790');
    expect(find.text('ENTREGADO'), findsOneWidget);
  });

  test('procesa pickup, inicio y confirmación OTP', () async {
    final repository = _Repository();
    final viewModel = DeliveryTrackingViewModel(repository);
    await viewModel.attach(_delivery(DeliveryStatus.assigned));

    expect(viewModel.state, ViewState.success);
    expect(await viewModel.markPickedUp(), isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.pickedUp);

    expect(await viewModel.startTrip(), isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.inTransit);

    expect(await viewModel.confirmOtp('135790'), isTrue);
    expect(repository.receivedOtp, '135790');
    expect(viewModel.delivery?.status, DeliveryStatus.delivered);
  });

  test('rechaza OTP que no tenga seis dígitos', () async {
    final repository = _Repository();
    final viewModel = DeliveryTrackingViewModel(repository);
    await viewModel.attach(_delivery(DeliveryStatus.inTransit));

    expect(await viewModel.confirmOtp('123'), isFalse);
    expect(repository.receivedOtp, isNull);
    expect(viewModel.errorMessage, contains('6 dígitos'));
  });

  test('registra abandono antes del recojo', () async {
    final viewModel = DeliveryTrackingViewModel(_Repository());
    await viewModel.attach(_delivery(DeliveryStatus.assigned));

    final accepted = await viewModel.abandon(
      reason: AbandonmentReason.emergency,
      notes: 'Emergencia familiar',
    );

    expect(accepted, isTrue);
    expect(viewModel.abandoned, isTrue);
  });

  test('registra incidencia después del recojo', () async {
    final viewModel = DeliveryTrackingViewModel(_Repository());
    await viewModel.attach(_delivery(DeliveryStatus.inTransit));

    final accepted = await viewModel.reportIncident(
      type: IncidentType.accident,
      description: 'Accidente menor durante el traslado',
    );

    expect(accepted, isTrue);
    expect(viewModel.delivery?.status, DeliveryStatus.incident);
  });
}

class _Repository implements DeliveryRepository {
  String? receivedOtp;

  @override
  Future<DeliveryTracking> getTracking(String deliveryId) async =>
      DeliveryTracking(
        deliveryId: deliveryId,
        status: DeliveryStatus.assigned,
        events: [
          TrackingEvent(
            status: DeliveryStatus.assigned,
            occurredAt: DateTime(2026, 12, 2),
            label: 'Repartidor asignado',
          ),
        ],
      );

  @override
  Future<Delivery> markPickedUp(String deliveryId) async =>
      _delivery(DeliveryStatus.pickedUp);

  @override
  Future<Delivery> startTrip(String deliveryId) async =>
      _delivery(DeliveryStatus.inTransit);

  @override
  Future<Delivery> confirmDelivery(String deliveryId, String otp) async {
    receivedOtp = otp;
    return _delivery(DeliveryStatus.delivered);
  }

  @override
  Future<DeliveryActionResult> abandonDelivery({
    required String deliveryId,
    required AbandonmentReason reason,
    String? notes,
  }) async => const DeliveryActionResult(
    accepted: true,
    message: 'Reasignación iniciada.',
  );

  @override
  Future<IncidentResult> reportIncident({
    required String deliveryId,
    required IncidentType type,
    required String description,
    List<String> evidenceUrls = const [],
  }) async => IncidentResult(
    incidentId: 'incident-1',
    deliveryId: deliveryId,
    deliveryStatus: DeliveryStatus.incident,
    createdAt: DateTime(2026, 12, 2),
  );

  @override
  Future<Delivery> acceptOffer({
    required String offerId,
    required String idempotencyKey,
  }) => throw UnimplementedError();

  @override
  Future<Delivery> getDelivery(String deliveryId) => throw UnimplementedError();

  @override
  Future<List<DeliveryOffer>> getOffers() => throw UnimplementedError();

  @override
  Future<void> rejectOffer(String offerId) => throw UnimplementedError();
}

Delivery _delivery(DeliveryStatus status) => Delivery(
  id: 'delivery-1',
  orderId: 'order-1',
  courierId: 'courier-1',
  status: status,
  pickup: const DeliveryPlace(
    label: 'Cafetería Central',
    building: 'F',
    latitude: -12.08,
    longitude: -76.97,
  ),
  dropoff: const DeliveryPlace(
    label: 'Aula V-305',
    building: 'V',
    latitude: -12.09,
    longitude: -76.98,
  ),
  assignedAt: DateTime(2026, 12, 2),
  updatedAt: DateTime(2026, 12, 2),
);
