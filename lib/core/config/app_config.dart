class AppConfig {
  const AppConfig();

  static const _apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://10.0.2.2:3001',
  );

  String get apiBaseUrl => _apiBaseUrl;
}
