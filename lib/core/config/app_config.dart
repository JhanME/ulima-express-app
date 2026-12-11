import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig();

  /// Gateway on EC2 used by release builds. It is plain HTTP until the
  /// gateway gets a domain and TLS; see network_security_config.xml.
  static const productionApiBaseUrl = 'http://18.220.121.36:3001';

  /// Host machine as seen from the Android emulator.
  static const developmentApiBaseUrl = 'http://10.0.2.2:3001';

  /// `--dart-define=API_BASE_URL=...` always wins. Without it, release builds
  /// use production and debug/profile builds use the local gateway.
  static const _apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: kReleaseMode ? productionApiBaseUrl : developmentApiBaseUrl,
  );

  String get apiBaseUrl => _apiBaseUrl;
}
