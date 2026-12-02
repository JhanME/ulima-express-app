enum AvailabilityStatus {
  available('DISPONIBLE'),
  unavailable('NO_DISPONIBLE'),
  busy('OCUPADO');

  const AvailabilityStatus(this.apiValue);
  final String apiValue;

  static AvailabilityStatus fromApi(String value) => switch (value) {
    'DISPONIBLE' => available,
    'OCUPADO' => busy,
    _ => unavailable,
  };
}

class CourierProfile {
  const CourierProfile({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.enabled,
    required this.availability,
    required this.locationConsent,
    this.activeDeliveryId,
  });
  final String id;
  final String userId;
  final String fullName;
  final bool enabled;
  final AvailabilityStatus availability;
  final bool locationConsent;
  final String? activeDeliveryId;

  CourierProfile copyWith({
    AvailabilityStatus? availability,
    bool? locationConsent,
  }) => CourierProfile(
    id: id,
    userId: userId,
    fullName: fullName,
    enabled: enabled,
    availability: availability ?? this.availability,
    locationConsent: locationConsent ?? this.locationConsent,
    activeDeliveryId: activeDeliveryId,
  );
}
