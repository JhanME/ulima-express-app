import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/core/network/api_exception.dart';
import 'package:ulimaespress/core/presentation/view_state.dart';
import 'package:ulimaespress/features/courier/domain/models/courier_profile.dart';
import 'package:ulimaespress/features/courier/domain/repositories/courier_repository.dart';
import 'package:ulimaespress/features/courier/presentation/courier_home_view_model.dart';

void main() {
  test('carga perfil y activa disponibilidad', () async {
    final viewModel = CourierHomeViewModel(_CourierRepository());
    await viewModel.load();
    expect(viewModel.state, ViewState.success);
    expect(viewModel.profile?.availability, AvailabilityStatus.unavailable);

    await viewModel.setAvailable(true);
    expect(viewModel.profile?.availability, AvailabilityStatus.available);
    expect(viewModel.profile?.locationConsent, isTrue);
  });

  test('invalida la sesión cuando el perfil responde 401', () async {
    int? invalidStatus;
    final viewModel = CourierHomeViewModel(
      _CourierRepository(loadError: 401),
      onSessionInvalid: (statusCode) async => invalidStatus = statusCode,
    );

    await viewModel.load();

    expect(invalidStatus, 401);
  });
}

class _CourierRepository implements CourierRepository {
  _CourierRepository({this.loadError});
  final int? loadError;

  var profile = const CourierProfile(
    id: 'courier-1',
    userId: 'user-1',
    fullName: 'Alex Mocaico',
    enabled: true,
    availability: AvailabilityStatus.unavailable,
    locationConsent: false,
  );

  @override
  Future<CourierProfile> getProfile() async {
    if (loadError != null) {
      throw ApiException(message: 'Unauthorized', statusCode: loadError);
    }
    return profile;
  }

  @override
  Future<CourierProfile> updateAvailability({
    required CourierProfile currentProfile,
    required AvailabilityStatus availability,
    required bool locationConsent,
  }) async {
    profile = currentProfile.copyWith(
      availability: availability,
      locationConsent: locationConsent,
    );
    return profile;
  }
}
