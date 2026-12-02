import '../models/courier_profile.dart';

abstract interface class CourierRepository {
  Future<CourierProfile> getProfile();
  Future<CourierProfile> updateAvailability({
    required CourierProfile currentProfile,
    required AvailabilityStatus availability,
    required bool locationConsent,
  });
}
