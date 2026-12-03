import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/repositories/courier_role_repository.dart';
import '../data_sources/auth_remote_data_source.dart';
import '../dtos/user_profile_dto.dart';

class CourierRoleRepositoryImpl implements CourierRoleRepository {
  const CourierRoleRepositoryImpl(this._remote, this._storage);

  final AuthRemoteDataSource _remote;
  final FlutterSecureStorage _storage;

  String _key(String userId) =>
      'courier_role_request_${Uri.encodeComponent(userId)}';

  @override
  Future<UserProfile> profile() =>
      _parse(() async => (await _remote.profile()).profile);

  @override
  Future<CourierRoleRequest> submit() =>
      _parse(() async => (await _remote.requestCourierRole()).request);

  @override
  Future<CourierRoleRequest?> readPending(String userId) async {
    final value = await _storage.read(key: _key(userId));
    if (value == null) return null;
    try {
      return CourierRoleRequestDto.fromJson(
        jsonDecode(value) as Map<String, dynamic>,
      ).request;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  @override
  Future<void> savePending(String userId, CourierRoleRequest request) =>
      _storage.write(
        key: _key(userId),
        value: jsonEncode({
          'requestId': request.requestId,
          'status': request.status.name.toUpperCase(),
        }),
      );

  @override
  Future<void> clearPending(String userId) =>
      _storage.delete(key: _key(userId));

  Future<T> _parse<T>(Future<T> Function() load) async {
    try {
      return await load();
    } on FormatException {
      throw _invalidResponse;
    } on TypeError {
      throw _invalidResponse;
    }
  }

  static const _invalidResponse = ApiException(
    code: 'INVALID_RESPONSE',
    message: 'Respuesta de perfil inválida.',
  );
}
