class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.roles,
    required this.courierEnabled,
    required this.status,
  });

  final String id;
  final String fullName;
  final String email;
  final List<String> roles;
  final bool courierEnabled;
  final String status;
}

enum CourierRoleRequestStatus { pending }

class CourierRoleRequest {
  const CourierRoleRequest({
    required this.requestId,
    this.status = CourierRoleRequestStatus.pending,
  });

  final String requestId;
  final CourierRoleRequestStatus status;
}
