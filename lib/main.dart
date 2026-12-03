import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_store.dart';
import 'features/auth/data/data_sources/auth_remote_data_source.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/data/repositories/courier_role_repository_impl.dart';
import 'features/auth/data/storage/auth_user_store.dart';
import 'features/auth/data/storage/secure_mode_preference.dart';
import 'features/buyer/data/purchase_remote_data_source.dart';
import 'features/buyer/data/purchase_repository_impl.dart';
import 'features/courier/data/data_sources/courier_remote_data_source.dart';
import 'features/courier/data/repositories/courier_repository_impl.dart';
import 'features/delivery/data/data_sources/delivery_remote_data_source.dart';
import 'features/delivery/data/repositories/delivery_repository_impl.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const config = AppConfig();
  const secureStorage = FlutterSecureStorage();
  final tokenStore = SecureTokenStore(secureStorage);
  final apiClient = ApiClient(
    baseUrl: config.apiBaseUrl,
    client: http.Client(),
    tokenStore: tokenStore,
  );
  final authRemote = AuthRemoteDataSource(apiClient);

  runApp(
    UlExpressApp(
      courierRoleRepository: CourierRoleRepositoryImpl(
        authRemote,
        secureStorage,
      ),
      modePreference: SecureModePreference(secureStorage),
      purchaseRepository: PurchaseRepositoryImpl(
        PurchaseRemoteDataSource(apiClient),
      ),
      authRepository: AuthRepositoryImpl(
        remoteDataSource: authRemote,
        tokenStore: tokenStore,
        userStore: SecureAuthUserStore(secureStorage),
      ),
      courierRepository: CourierRepositoryImpl(
        CourierRemoteDataSource(apiClient),
      ),
      deliveryRepository: DeliveryRepositoryImpl(
        DeliveryRemoteDataSource(apiClient),
      ),
    ),
  );
}
