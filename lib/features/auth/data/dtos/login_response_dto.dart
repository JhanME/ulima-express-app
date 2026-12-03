import '../../domain/models/auth_session.dart';

class LoginResponseDto {
  const LoginResponseDto({
    required this.accessToken,
    required this.user,
    this.tokenType,
    this.expiresIn,
  });
  final String accessToken;
  final AuthUserDto user;
  final String? tokenType;
  final int? expiresIn;

  factory LoginResponseDto.fromJson(Map<String, dynamic> json) =>
      LoginResponseDto(
        accessToken: json['accessToken'] as String,
        tokenType: json['tokenType'] as String?,
        expiresIn: json['expiresIn'] as int?,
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
    this.photoUrl,
    this.courierEnabled,
  });
  final String id;
  final String fullName;
  final String email;
  final List<String> roles;
  final String? photoUrl;
  final bool? courierEnabled;

  factory AuthUserDto.fromJson(Map<String, dynamic> json) => AuthUserDto(
    id: json['id'] as String,
    fullName: json['fullName'] as String,
    email: json['email'] as String,
    roles: (json['roles'] as List<dynamic>).cast<String>(),
    courierEnabled: json['courierEnabled'] as bool?,
    photoUrl: switch (json['photoUrl'] ?? json['avatarUrl']) {
      final String url => url,
      _ => null,
    },
  );

  AuthUser toDomain() => AuthUser(
    id: id,
    fullName: fullName,
    email: email,
    roles: List.unmodifiable(roles),
    photoUrl: photoUrl,
    courierEnabled: courierEnabled,
  );
}
