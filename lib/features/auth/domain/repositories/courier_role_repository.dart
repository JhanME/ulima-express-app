import '../models/user_profile.dart';

abstract interface class CourierRoleRepository {
  Future<UserProfile> profile();
  Future<CourierRoleRequest> submit();
  Future<CourierRoleRequest?> readPending(String userId);
  Future<void> savePending(String userId, CourierRoleRequest request);
  Future<void> clearPending(String userId);
}
