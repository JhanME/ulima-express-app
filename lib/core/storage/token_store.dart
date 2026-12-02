import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class TokenStore {
  Future<String?> read();
  Future<void> save(String token, {bool persist = true});
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore(this._storage);

  static const _accessTokenKey = 'access_token';
  final FlutterSecureStorage _storage;
  String? _memoryToken;

  @override
  Future<String?> read() async =>
      _memoryToken ?? await _storage.read(key: _accessTokenKey);

  @override
  Future<void> save(String token, {bool persist = true}) async {
    _memoryToken = token;
    if (persist) {
      await _storage.write(key: _accessTokenKey, value: token);
    } else {
      await _storage.delete(key: _accessTokenKey);
    }
  }

  @override
  Future<void> clear() async {
    _memoryToken = null;
    await _storage.delete(key: _accessTokenKey);
  }
}
