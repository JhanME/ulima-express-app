import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/repositories/mode_preference.dart';

class SecureModePreference implements ModePreference {
  const SecureModePreference(this._storage);

  final FlutterSecureStorage _storage;

  String _key(String userId) => 'app_mode_${Uri.encodeComponent(userId)}';

  @override
  Future<AppMode?> read(String userId) async =>
      switch (await _storage.read(key: _key(userId))) {
        'buying' => AppMode.buying,
        'courier' => AppMode.courier,
        _ => null,
      };

  @override
  Future<void> save(String userId, AppMode mode) =>
      _storage.write(key: _key(userId), value: mode.name);
}
