import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/auth/domain/repositories/auth_repository.dart';
import 'package:ulimaespress/features/auth/presentation/app_session_controller.dart';

void main() {
  test('muestra login cuando no existe una sesión guardada', () async {
    final controller = AppSessionController(_AuthRepository());

    await controller.restore();

    expect(controller.state, AppSessionState.signedOut);
    expect(controller.notice, isNull);
  });

  test('restaura una sesión de repartidor', () async {
    final repository = _AuthRepository(restored: _session());
    final controller = AppSessionController(repository);

    await controller.restore();

    expect(controller.state, AppSessionState.signedIn);
    expect(controller.mode, AppMode.buying);
    expect(controller.canUseCourier, isTrue);
    expect(controller.session?.user.email, 'repartidor@aloe.ulima.edu.pe');
  });

  test(
    'restaura una cuenta compradora sin habilitar modo repartidor',
    () async {
      final repository = _AuthRepository(
        restored: _session(roles: const ['STUDENT']),
      );
      final controller = AppSessionController(repository);

      await controller.restore();

      expect(controller.state, AppSessionState.signedIn);
      expect(controller.mode, AppMode.buying);
      expect(controller.canUseCourier, isFalse);
      expect(repository.clearCount, 0);
    },
  );

  test('cambiar de modo no modifica ni limpia la sesión', () async {
    final repository = _AuthRepository(restored: _session());
    final controller = AppSessionController(repository);
    await controller.restore();

    controller.setMode(AppMode.courier);
    expect(controller.mode, AppMode.courier);
    expect(repository.clearCount, 0);

    controller.setMode(AppMode.buying);
    expect(controller.mode, AppMode.buying);
    expect(repository.clearCount, 0);
  });

  test('401 limpia la sesión y muestra el aviso de expiración', () async {
    final repository = _AuthRepository(restored: _session());
    final controller = AppSessionController(repository);
    await controller.restore();

    await controller.invalidate(401);

    expect(controller.state, AppSessionState.signedOut);
    expect(repository.clearCount, 1);
    expect(controller.notice, contains('expiró'));
  });

  test('403 conserva la cuenta y deshabilita el modo repartidor', () async {
    final repository = _AuthRepository(restored: _session());
    final controller = AppSessionController(repository);
    await controller.restore();

    await controller.invalidate(403);

    expect(controller.state, AppSessionState.signedIn);
    expect(controller.mode, AppMode.buying);
    expect(controller.canUseCourier, isFalse);
    expect(repository.clearCount, 0);
    expect(controller.notice, contains('ya no tiene acceso'));
  });

  test('cerrar sesión limpia credenciales sin mostrar error', () async {
    final repository = _AuthRepository(restored: _session());
    final controller = AppSessionController(repository);
    await controller.restore();

    await controller.signOut();

    expect(controller.state, AppSessionState.signedOut);
    expect(controller.notice, isNull);
    expect(repository.clearCount, 1);
  });
}

AuthSession _session({List<String> roles = const ['COURIER']}) => AuthSession(
  accessToken: 'token',
  user: AuthUser(
    id: 'user-1',
    fullName: 'Alex Mocaico',
    email: 'repartidor@aloe.ulima.edu.pe',
    roles: roles,
  ),
);

class _AuthRepository implements AuthRepository {
  _AuthRepository({this.restored});
  final AuthSession? restored;
  int clearCount = 0;

  @override
  Future<void> clearSession() async => clearCount++;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
    bool rememberSession = true,
  }) async => _session();

  @override
  Future<AuthSession?> restoreSession() async => restored;
}
