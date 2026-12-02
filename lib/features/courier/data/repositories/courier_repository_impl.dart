import '../../domain/models/courier_profile.dart';
import '../../domain/repositories/courier_repository.dart';
import '../data_sources/courier_remote_data_source.dart';

class CourierRepositoryImpl implements CourierRepository {
  const CourierRepositoryImpl(this._remoteDataSource);
  final CourierRemoteDataSource _remoteDataSource;

  @override
  Future<CourierProfile> getProfile() async =>
      (await _remoteDataSource.getProfile()).toDomain();

  @override
  Future<CourierProfile> updateAvailability({
    required CourierProfile currentProfile,
    required AvailabilityStatus availability,
    required bool locationConsent,
  }) async {
    await _remoteDataSource.updateAvailability(
      availability: availability,
      locationConsent: locationConsent,
    );
    return currentProfile.copyWith(
      availability: availability,
      locationConsent: locationConsent,
    );
  }
}
