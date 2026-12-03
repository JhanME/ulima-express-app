import '../../domain/models/user_profile.dart';

class UserProfileDto {
  const UserProfileDto(this.profile);

  final UserProfile profile;

  factory UserProfileDto.fromJson(Map<String, dynamic> json) => UserProfileDto(
    UserProfile(
      id: json['id'] as String,
      fullName: json['fullName'] as String,
      email: json['email'] as String,
      roles: List<String>.unmodifiable(json['roles'] as List),
      courierEnabled: json['courierEnabled'] as bool,
      status: json['status'] as String,
    ),
  );
}

class CourierRoleRequestDto {
  const CourierRoleRequestDto(this.request);

  final CourierRoleRequest request;

  factory CourierRoleRequestDto.fromJson(Map<String, dynamic> json) {
    final id = json['requestId'];
    if (id is! String || id.trim().isEmpty || json['status'] != 'PENDING') {
      throw const FormatException('Respuesta de solicitud inválida.');
    }
    return CourierRoleRequestDto(CourierRoleRequest(requestId: id));
  }
}
