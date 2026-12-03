import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/models/auth_session.dart';

abstract interface class AuthUserStore {
  Future<AuthUser?> read();
  Future<void> save(AuthUser user, {bool persist = true});
  Future<void> clear();
}

class SecureAuthUserStore implements AuthUserStore {
  SecureAuthUserStore(this._storage);

  static const _userKey = 'auth_user';
  final FlutterSecureStorage _storage;
  AuthUser? _memoryUser;

  @override
  Future<AuthUser?> read() async {
    if (_memoryUser != null) return _memoryUser;
    final encoded = await _storage.read(key: _userKey);
    if (encoded == null || encoded.isEmpty) return null;

    try {
      final json = jsonDecode(encoded) as Map<String, dynamic>;
      final user = AuthUser(
        id: json['id'] as String,
        fullName: json['fullName'] as String,
        email: json['email'] as String,
        roles: (json['roles'] as List<dynamic>).cast<String>(),
        photoUrl: json['photoUrl'] as String?,
        courierEnabled: json['courierEnabled'] as bool?,
      );
      _memoryUser = user;
      return user;
    } on Object {
      await clear();
      return null;
    }
  }

  @override
  Future<void> save(AuthUser user, {bool persist = true}) async {
    _memoryUser = user;
    if (!persist) {
      await _storage.delete(key: _userKey);
      return;
    }

    await _storage.write(
      key: _userKey,
      value: jsonEncode({
        'id': user.id,
        'fullName': user.fullName,
        'email': user.email,
        'roles': user.roles,
        'photoUrl': user.photoUrl,
        'courierEnabled': user.courierEnabled,
      }),
    );
  }

  @override
  Future<void> clear() async {
    _memoryUser = null;
    await _storage.delete(key: _userKey);
  }
}
