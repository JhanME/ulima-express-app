import '../../domain/models/auth_session.dart';

class LoginResponseDto {
  const LoginResponseDto({required this.accessToken, required this.user});
  final String accessToken;
  final AuthUserDto user;

  factory LoginResponseDto.fromJson(Map<String, dynamic> json) =>
      LoginResponseDto(
        accessToken: json['accessToken'] as String,
        user: AuthUserDto.fromJson(json['user'] as Map<String, dynamic>),
      );

  AuthSession toDomain() =>
      AuthSession(accessToken: accessToken, user: user.toDomain());
}

class AuthUserDto {
  const AuthUserDto({
    required this.id,
    required this.fullName,
    required this.email,
    required this.roles,
  });
  final String id;
  final String fullName;
  final String email;
  final List<String> roles;

  factory AuthUserDto.fromJson(Map<String, dynamic> json) => AuthUserDto(
    id: json['id'] as String,
    fullName: json['fullName'] as String,
    email: json['email'] as String,
    roles: (json['roles'] as List<dynamic>).cast<String>(),
  );

  AuthUser toDomain() => AuthUser(
    id: id,
    fullName: fullName,
    email: email,
    roles: List.unmodifiable(roles),
  );
}
