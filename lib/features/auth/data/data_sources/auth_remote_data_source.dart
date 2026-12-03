import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../dtos/login_response_dto.dart';
import '../dtos/registration_dto.dart';
import '../dtos/user_profile_dto.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._apiClient);
  final ApiClient _apiClient;
  static const _auth = '/api/v1/auth';

  Future<RegistrationDto> register({
    required String fullName,
    required String email,
    required String password,
  }) async => RegistrationDto.fromJson(
    await _post('/register', {
      'fullName': fullName,
      'email': email,
      'password': password,
    }),
  );

  Future<void> verify(String email, String code) async {
    final result = await _post('/verify', {'email': email, 'code': code});
    if (result['verified'] != true) throw _invalidResponse;
  }

  Future<void> resendVerification(String email) async {
    await _post('/verification/resend', {'email': email});
  }

  Future<void> forgotPassword(String email) async {
    await _post('/password/forgot', {'email': email});
  }

  Future<void> resetPassword(String email, String code, String password) async {
    final result = await _post('/password/reset', {
      'email': email,
      'code': code,
      'newPassword': password,
    });
    if (result['passwordReset'] != true) throw _invalidResponse;
  }

  Future<LoginResponseDto> login({
    required String email,
    required String password,
  }) async {
    final json = await _post('/login', {'email': email, 'password': password});
    if (json['accessToken'] is! String ||
        (json['accessToken'] as String).trim().isEmpty) {
      throw _invalidResponse;
    }
    return LoginResponseDto.fromJson(json);
  }

  Future<UserProfileDto> profile() async =>
      UserProfileDto.fromJson(await _apiClient.get('/api/v1/users/me'));

  Future<CourierRoleRequestDto> requestCourierRole() async =>
      CourierRoleRequestDto.fromJson(
        await _apiClient.post('/api/v1/users/me/courier-role-request'),
      );

  Future<void> logout() async {
    await _apiClient.post('$_auth/logout');
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) =>
      _apiClient.post('$_auth$path', authenticated: false, body: body);

  static const _invalidResponse = ApiException(
    code: 'INVALID_RESPONSE',
    message: 'Respuesta inválida.',
  );
}
