import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/auth/presentation/app_session_controller.dart';
import 'package:ulimaespress/features/buyer/presentation/buyer_home_page.dart';

void main() {
  testWidgets('cuenta compradora no muestra el modo repartidor', (
    tester,
  ) async {
    await tester.pumpWidget(_app(canUseCourier: false));

    expect(find.text('Comprar'), findsOneWidget);
    expect(find.text('Repartir'), findsNothing);
    expect(find.text('Modo comprador'), findsOneWidget);
  });

  testWidgets('cuenta habilitada puede seleccionar el modo repartidor', (
    tester,
  ) async {
    AppMode? selectedMode;
    await tester.pumpWidget(
      _app(canUseCourier: true, onModeChanged: (mode) => selectedMode = mode),
    );

    await tester.tap(find.text('Repartir'));
    await tester.pump();

    expect(selectedMode, AppMode.courier);
  });
}

Widget _app({
  required bool canUseCourier,
  ValueChanged<AppMode>? onModeChanged,
}) => MaterialApp(
  home: BuyerHomePage(
    user: const AuthUser(
      id: 'user-1',
      fullName: 'Andrea Rojas',
      email: 'andrea@aloe.ulima.edu.pe',
      roles: ['STUDENT'],
    ),
    canUseCourier: canUseCourier,
    notice: null,
    onModeChanged: onModeChanged ?? (_) {},
    onLogout: () async {},
  ),
);
