import '../../../../core/network/api_client.dart';
import '../../domain/models/courier_profile.dart';
import '../dtos/courier_profile_dto.dart';

class CourierRemoteDataSource {
  const CourierRemoteDataSource(this._apiClient);
  final ApiClient _apiClient;

  Future<CourierProfileDto> getProfile() async {
    final json = await _apiClient.get('/api/couriers/me');
    return CourierProfileDto.fromJson(json);
  }

  Future<void> updateAvailability({
    required AvailabilityStatus availability,
    required bool locationConsent,
  }) async {
    await _apiClient.patch(
      '/api/couriers/me/availability',
      body: {
        'availability': availability.apiValue,
        'locationConsent': locationConsent,
      },
    );
  }
}
