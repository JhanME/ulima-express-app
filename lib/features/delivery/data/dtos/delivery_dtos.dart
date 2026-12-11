import '../../domain/models/delivery_models.dart';

class PlaceDto {
  const PlaceDto({
    required this.label,
    required this.building,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  final String building;
  final double latitude;
  final double longitude;

  factory PlaceDto.fromJson(Map<String, dynamic> json) => PlaceDto(
    label: json['label'] as String,
    building: json['building'] as String,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
  );

  DeliveryPlace toDomain() => DeliveryPlace(
    label: label,
    building: building,
    latitude: latitude,
    longitude: longitude,
  );
}

class MoneyDto {
  const MoneyDto({required this.amount, required this.currency});
  final double amount;
  final String currency;

  factory MoneyDto.fromJson(Map<String, dynamic> json) => MoneyDto(
    amount: (json['amount'] as num).toDouble(),
    currency: json['currency'] as String,
  );

  Money toDomain() => Money(amount: amount, currency: currency);
}

class DeliveryOfferDto {
  const DeliveryOfferDto({
    required this.id,
    required this.orderId,
    required this.pickup,
    required this.dropoff,
    required this.distanceMeters,
    required this.estimatedMinutes,
    required this.compensation,
    required this.status,
    required this.expiresAt,
    this.deliveryId,
    this.roundNumber,
  });

  final String id;
  final String orderId;
  final String? deliveryId;
  final int? roundNumber;
  final PlaceDto pickup;
  final PlaceDto dropoff;
  final int distanceMeters;
  final int estimatedMinutes;
  final MoneyDto compensation;
  final String status;
  final DateTime expiresAt;

  factory DeliveryOfferDto.fromJson(Map<String, dynamic> json) =>
      DeliveryOfferDto(
        id: json['id'] as String,
        orderId: json['orderId'] as String,
        pickup: PlaceDto.fromJson(json['pickup'] as Map<String, dynamic>),
        dropoff: PlaceDto.fromJson(json['dropoff'] as Map<String, dynamic>),
        distanceMeters: json['distanceMeters'] as int,
        estimatedMinutes: json['estimatedMinutes'] as int,
        compensation: MoneyDto.fromJson(
          json['compensation'] as Map<String, dynamic>,
        ),
        status: json['status'] as String,
        expiresAt: DateTime.parse(json['expiresAt'] as String),
        deliveryId: json['deliveryId'] is String
            ? json['deliveryId'] as String
            : null,
        roundNumber: _roundNumber(json['roundNumber']),
      );

  /// Optional: older responses omit it. Only a positive whole number counts.
  static int? _roundNumber(Object? value) {
    if (value is int) return value > 0 ? value : null;
    if (value is double && value == value.roundToDouble() && value > 0) {
      return value.toInt();
    }
    return null;
  }

  DeliveryOffer toDomain() => DeliveryOffer(
    id: id,
    orderId: orderId,
    deliveryId: deliveryId,
    roundNumber: roundNumber,
    pickup: pickup.toDomain(),
    dropoff: dropoff.toDomain(),
    distanceMeters: distanceMeters,
    estimatedMinutes: estimatedMinutes,
    compensation: compensation.toDomain(),
    status: _offerStatus(status),
    expiresAt: expiresAt,
  );
}

class OffersResponseDto {
  const OffersResponseDto({required this.items, required this.total});
  final List<DeliveryOfferDto> items;
  final int total;

  factory OffersResponseDto.fromJson(Map<String, dynamic> json) =>
      OffersResponseDto(
        items: (json['items'] as List<dynamic>)
            .map(
              (item) => DeliveryOfferDto.fromJson(item as Map<String, dynamic>),
            )
            .toList(growable: false),
        total: json['total'] as int,
      );

  List<DeliveryOffer> toDomain() =>
      items.map((item) => item.toDomain()).toList(growable: false);
}

class DeliveryDto {
  const DeliveryDto({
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
  final String status;
  final PlaceDto pickup;
  final PlaceDto dropoff;
  final DateTime? assignedAt;
  final DateTime updatedAt;

  factory DeliveryDto.fromJson(Map<String, dynamic> json) => DeliveryDto(
    id: json['id'] as String,
    orderId: json['orderId'] as String,
    courierId: json['courierId'] as String?,
    status: json['status'] as String,
    pickup: PlaceDto.fromJson(json['pickup'] as Map<String, dynamic>),
    dropoff: PlaceDto.fromJson(json['dropoff'] as Map<String, dynamic>),
    assignedAt: _nullableDate(json['assignedAt']),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  Delivery toDomain() => Delivery(
    id: id,
    orderId: orderId,
    courierId: courierId,
    status: _deliveryStatus(status),
    pickup: pickup.toDomain(),
    dropoff: dropoff.toDomain(),
    assignedAt: assignedAt,
    updatedAt: updatedAt,
  );
}

class TrackingResponseDto {
  const TrackingResponseDto({
    required this.deliveryId,
    required this.status,
    required this.events,
    this.estimatedArrivalAt,
    this.serviceInstance,
  });

  final String deliveryId;
  final String status;
  final DateTime? estimatedArrivalAt;
  final List<TrackingEventDto> events;
  final String? serviceInstance;

  factory TrackingResponseDto.fromJson(
    Map<String, dynamic> json, {
    String? serviceInstance,
  }) => TrackingResponseDto(
    serviceInstance: serviceInstance,
    deliveryId: json['deliveryId'] as String,
    status: json['status'] as String,
    estimatedArrivalAt: _nullableDate(json['estimatedArrivalAt']),
    events: (json['events'] as List<dynamic>)
        .map(
          (event) => TrackingEventDto.fromJson(event as Map<String, dynamic>),
        )
        .toList(growable: false),
  );

  DeliveryTracking toDomain() => DeliveryTracking(
    deliveryId: deliveryId,
    serviceInstance: serviceInstance,
    status: _deliveryStatus(status),
    estimatedArrivalAt: estimatedArrivalAt,
    events: events.map((event) => event.toDomain()).toList(growable: false),
  );
}

class TrackingEventDto {
  const TrackingEventDto({
    required this.status,
    required this.occurredAt,
    required this.label,
    this.actorLabel,
  });

  final String status;
  final DateTime occurredAt;
  final String label;
  final String? actorLabel;

  factory TrackingEventDto.fromJson(Map<String, dynamic> json) {
    // Optional field: older backends omit it. Anything that is not a
    // non-empty string is treated as missing.
    final actor = json['actorLabel'];
    return TrackingEventDto(
      status: json['status'] as String,
      occurredAt: DateTime.parse(json['occurredAt'] as String),
      label: json['label'] as String,
      actorLabel: actor is String && actor.trim().isNotEmpty
          ? actor.trim()
          : null,
    );
  }

  TrackingEvent toDomain() => TrackingEvent(
    status: _deliveryStatus(status),
    occurredAt: occurredAt,
    label: label,
    actorLabel: actorLabel,
  );
}

class ActionResponseDto {
  const ActionResponseDto({required this.accepted, required this.message});
  final bool accepted;
  final String message;

  factory ActionResponseDto.fromJson(Map<String, dynamic> json) =>
      ActionResponseDto(
        accepted: json['accepted'] as bool,
        message: json['message'] as String,
      );

  DeliveryActionResult toDomain() =>
      DeliveryActionResult(accepted: accepted, message: message);
}

class IncidentResponseDto {
  const IncidentResponseDto({
    required this.incidentId,
    required this.deliveryId,
    required this.deliveryStatus,
    required this.createdAt,
  });

  final String incidentId;
  final String deliveryId;
  final String deliveryStatus;
  final DateTime createdAt;

  factory IncidentResponseDto.fromJson(Map<String, dynamic> json) =>
      IncidentResponseDto(
        incidentId: json['incidentId'] as String,
        deliveryId: json['deliveryId'] as String,
        deliveryStatus: json['deliveryStatus'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  IncidentResult toDomain() => IncidentResult(
    incidentId: incidentId,
    deliveryId: deliveryId,
    deliveryStatus: _deliveryStatus(deliveryStatus),
    createdAt: createdAt,
  );
}

DateTime? _nullableDate(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

OfferStatus _offerStatus(String value) => switch (value) {
  'PENDING' => OfferStatus.pending,
  'ACCEPTED' => OfferStatus.accepted,
  'REJECTED' => OfferStatus.rejected,
  'EXPIRED' => OfferStatus.expired,
  'INVALIDATED' => OfferStatus.invalidated,
  _ => throw FormatException('OfferStatus desconocido: $value'),
};

DeliveryStatus _deliveryStatus(String value) => switch (value) {
  'BUSCANDO_REPARTIDOR' => DeliveryStatus.searchingCourier,
  'ASIGNADO' => DeliveryStatus.assigned,
  'RECOGIDO' => DeliveryStatus.pickedUp,
  'EN_CAMINO' => DeliveryStatus.inTransit,
  'ENTREGADO' => DeliveryStatus.delivered,
  'SIN_REPARTIDOR' => DeliveryStatus.noCourier,
  'EN_INCIDENCIA' => DeliveryStatus.incident,
  'CANCELADO' => DeliveryStatus.cancelled,
  _ => throw FormatException('DeliveryStatus desconocido: $value'),
};
