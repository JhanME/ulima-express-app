class AuthSession {
  const AuthSession({required this.accessToken, required this.user});
  final String accessToken;
  final AuthUser user;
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
