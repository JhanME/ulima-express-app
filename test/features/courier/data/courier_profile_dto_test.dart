import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/features/courier/data/dtos/courier_profile_dto.dart';
import 'package:ulimaespress/features/courier/domain/models/courier_profile.dart';

void main() {
  test('mapea CourierProfile del contrato OpenAPI', () {
    final dto = CourierProfileDto.fromJson(const {
      'id': 'courier-001',
      'userId': 'usr-courier-001',
      'fullName': 'Alex Mocaico',
      'enabled': true,
      'availability': 'NO_DISPONIBLE',
      'locationConsent': false,
      'activeDeliveryId': null,
    });
    final profile = dto.toDomain();
    expect(profile.availability, AvailabilityStatus.unavailable);
    expect(profile.fullName, 'Alex Mocaico');
  });
}
