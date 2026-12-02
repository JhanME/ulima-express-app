import '../../domain/models/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../data_sources/delivery_remote_data_source.dart';

class DeliveryRepositoryImpl implements DeliveryRepository {
  const DeliveryRepositoryImpl(this._remoteDataSource);
  final DeliveryRemoteDataSource _remoteDataSource;

  @override
  Future<List<DeliveryOffer>> getOffers() async =>
      (await _remoteDataSource.getOffers()).toDomain();

  @override
  Future<Delivery> acceptOffer({
    required String offerId,
    required String idempotencyKey,
  }) async => (await _remoteDataSource.acceptOffer(
    offerId: offerId,
    idempotencyKey: idempotencyKey,
  )).toDomain();

  @override
  Future<void> rejectOffer(String offerId) =>
      _remoteDataSource.rejectOffer(offerId);

  @override
  Future<Delivery> getDelivery(String deliveryId) async =>
      (await _remoteDataSource.getDelivery(deliveryId)).toDomain();

  @override
  Future<Delivery> markPickedUp(String deliveryId) async =>
      (await _remoteDataSource.markPickedUp(deliveryId)).toDomain();

  @override
  Future<Delivery> startTrip(String deliveryId) async =>
      (await _remoteDataSource.startTrip(deliveryId)).toDomain();

  @override
  Future<DeliveryTracking> getTracking(String deliveryId) async =>
      (await _remoteDataSource.getTracking(deliveryId)).toDomain();

  @override
  Future<Delivery> confirmDelivery(String deliveryId, String otp) async =>
      (await _remoteDataSource.confirmDelivery(deliveryId, otp)).toDomain();

  @override
  Future<DeliveryActionResult> abandonDelivery({
    required String deliveryId,
    required AbandonmentReason reason,
    String? notes,
  }) async => (await _remoteDataSource.abandonDelivery(
    deliveryId: deliveryId,
    reason: reason,
    notes: notes,
  )).toDomain();

  @override
  Future<IncidentResult> reportIncident({
    required String deliveryId,
    required IncidentType type,
    required String description,
    List<String> evidenceUrls = const [],
  }) async => (await _remoteDataSource.reportIncident(
    deliveryId: deliveryId,
    type: type,
    description: description,
    evidenceUrls: evidenceUrls,
  )).toDomain();
}
