enum OfferStatus { pending, accepted, rejected, expired, invalidated }

enum DeliveryStatus {
  searchingCourier,
  assigned,
  pickedUp,
  inTransit,
  delivered,
  noCourier,
  incident,
  cancelled,
}

enum AbandonmentReason { emergency, vehicleIssue, personal, other }

enum IncidentType {
  accident,
  orderDamaged,
  customerUnavailable,
  security,
  other,
}

class DeliveryPlace {
  const DeliveryPlace({
    required this.label,
    required this.building,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  final String building;
  final double latitude;
  final double longitude;
}

class Money {
  const Money({required this.amount, required this.currency});
  final double amount;
  final String currency;
}

class DeliveryOffer {
  const DeliveryOffer({
    required this.id,
    required this.orderId,
    required this.pickup,
    required this.dropoff,
    required this.distanceMeters,
    required this.estimatedMinutes,
    required this.compensation,
    required this.status,
    required this.expiresAt,
  });

  final String id;
  final String orderId;
  final DeliveryPlace pickup;
  final DeliveryPlace dropoff;
  final int distanceMeters;
  final int estimatedMinutes;
  final Money compensation;
  final OfferStatus status;
  final DateTime expiresAt;
}

class Delivery {
  const Delivery({
    required this.id,
    required this.orderId,
    required this.status,
    required this.pickup,
    required this.dropoff,
    required this.updatedAt,
    this.courierId,
    this.assignedAt,
  });

  final String id;
  final String orderId;
  final String? courierId;
  final DeliveryStatus status;
  final DeliveryPlace pickup;
  final DeliveryPlace dropoff;
  final DateTime? assignedAt;
  final DateTime updatedAt;

  Delivery copyWith({DeliveryStatus? status}) => Delivery(
    id: id,
    orderId: orderId,
    courierId: courierId,
    status: status ?? this.status,
    pickup: pickup,
    dropoff: dropoff,
    assignedAt: assignedAt,
    updatedAt: DateTime.now(),
  );
}

class TrackingEvent {
  const TrackingEvent({
    required this.status,
    required this.occurredAt,
    required this.label,
  });

  final DeliveryStatus status;
  final DateTime occurredAt;
  final String label;
}

class DeliveryTracking {
  const DeliveryTracking({
    required this.deliveryId,
    required this.status,
    required this.events,
    this.estimatedArrivalAt,
  });

  final String deliveryId;
  final DeliveryStatus status;
  final DateTime? estimatedArrivalAt;
  final List<TrackingEvent> events;
}

class DeliveryActionResult {
  const DeliveryActionResult({required this.accepted, required this.message});
  final bool accepted;
  final String message;
}

class IncidentResult {
  const IncidentResult({
    required this.incidentId,
    required this.deliveryId,
    required this.deliveryStatus,
    required this.createdAt,
  });

  final String incidentId;
  final String deliveryId;
  final DeliveryStatus deliveryStatus;
  final DateTime createdAt;
}

extension AbandonmentReasonApi on AbandonmentReason {
  String get apiValue => switch (this) {
    AbandonmentReason.emergency => 'EMERGENCY',
    AbandonmentReason.vehicleIssue => 'VEHICLE_ISSUE',
    AbandonmentReason.personal => 'PERSONAL',
    AbandonmentReason.other => 'OTHER',
  };
}

extension IncidentTypeApi on IncidentType {
  String get apiValue => switch (this) {
    IncidentType.accident => 'ACCIDENT',
    IncidentType.orderDamaged => 'ORDER_DAMAGED',
    IncidentType.customerUnavailable => 'CUSTOMER_UNAVAILABLE',
    IncidentType.security => 'SECURITY',
    IncidentType.other => 'OTHER',
  };
}
