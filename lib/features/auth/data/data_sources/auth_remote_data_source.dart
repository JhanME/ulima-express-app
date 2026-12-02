import '../../../../core/network/api_client.dart';
import '../dtos/login_response_dto.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._apiClient);
  final ApiClient _apiClient;

  Future<LoginResponseDto> login({
    required String email,
    required String password,
  }) async {
    final json = await _apiClient.post(
      '/api/auth/login',
      authenticated: false,
      body: {'email': email, 'password': password},
    );
    return LoginResponseDto.fromJson(json);
  }
}
