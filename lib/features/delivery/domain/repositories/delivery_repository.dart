import '../models/delivery_models.dart';

abstract interface class DeliveryRepository {
  Future<List<DeliveryOffer>> getOffers();

  Future<Delivery> acceptOffer({
    required String offerId,
    required String idempotencyKey,
  });

  Future<void> rejectOffer(String offerId);
  Future<Delivery> getDelivery(String deliveryId);
  Future<Delivery> markPickedUp(String deliveryId);
  Future<Delivery> startTrip(String deliveryId);
  Future<DeliveryTracking> getTracking(String deliveryId);
  Future<Delivery> confirmDelivery(String deliveryId, String otp);

  Future<DeliveryActionResult> abandonDelivery({
    required String deliveryId,
    required AbandonmentReason reason,
    String? notes,
  });

  Future<IncidentResult> reportIncident({
    required String deliveryId,
    required IncidentType type,
    required String description,
    List<String> evidenceUrls = const [],
  });
}
