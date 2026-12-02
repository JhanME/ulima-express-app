import '../../domain/models/courier_profile.dart';

class CourierProfileDto {
  const CourierProfileDto({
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
  final String availability;
  final bool locationConsent;
  final String? activeDeliveryId;

  factory CourierProfileDto.fromJson(Map<String, dynamic> json) =>
      CourierProfileDto(
        id: json['id'] as String,
        userId: json['userId'] as String,
        fullName: json['fullName'] as String,
        enabled: json['enabled'] as bool,
        availability: json['availability'] as String,
        locationConsent: json['locationConsent'] as bool,
        activeDeliveryId: json['activeDeliveryId'] as String?,
      );

  CourierProfile toDomain() => CourierProfile(
    id: id,
    userId: userId,
    fullName: fullName,
    enabled: enabled,
    availability: AvailabilityStatus.fromApi(availability),
    locationConsent: locationConsent,
    activeDeliveryId: activeDeliveryId,
  );
}
