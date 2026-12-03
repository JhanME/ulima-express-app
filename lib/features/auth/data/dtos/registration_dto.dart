import '../../domain/models/registration.dart';

class RegistrationDto {
  const RegistrationDto({required this.userId, required this.status});

  factory RegistrationDto.fromJson(Map<String, dynamic> json) =>
      RegistrationDto(
        userId: json['userId'] as String,
        status: json['status'] as String,
      );

  final String userId;
  final String status;

  Registration toDomain() => Registration(userId: userId, status: status);
}
