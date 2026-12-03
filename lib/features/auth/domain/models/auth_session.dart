import 'user_profile.dart';

class AuthSession {
  const AuthSession({required this.accessToken, required this.user});
  final String accessToken;
  final AuthUser user;

  AuthSession withProfile(UserProfile profile) {
    if (profile.id != user.id) {
      throw const FormatException('El perfil no coincide con la sesión.');
    }
    return AuthSession(
      accessToken: accessToken,
      user: AuthUser(
        id: user.id,
        fullName: profile.fullName,
        email: profile.email,
        // These roles were issued with this token.
        roles: user.roles,
        photoUrl: user.photoUrl,
        courierEnabled: profile.courierEnabled,
      ),
    );
  }
}

class AuthUser {
  const AuthUser({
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
}
