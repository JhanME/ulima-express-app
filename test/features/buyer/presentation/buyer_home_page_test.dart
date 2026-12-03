import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/auth/presentation/app_mode_bar.dart';
import 'package:ulimaespress/features/auth/presentation/app_session_controller.dart';
import 'package:ulimaespress/features/buyer/presentation/buyer_home_page.dart';

void main() {
  testWidgets('cuenta compradora no muestra el modo repartidor', (
    tester,
  ) async {
    await tester.pumpWidget(_app(canUseCourier: false));

    expect(find.text('Modo Repartidor'), findsNothing);
    expect(find.text('Modo comprador'), findsOneWidget);
    expect(find.text('AR'), findsOneWidget);
    expect(find.byType(CircleAvatar), findsOneWidget);
    await tester.tap(find.byTooltip('Abrir perfil'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Andrea Rojas'), findsOneWidget);
    expect(find.text('andrea@aloe.ulima.edu.pe'), findsOneWidget);
    expect(find.text('Modo Comprador'), findsOneWidget);
    expect(find.text('Modo Repartidor'), findsNothing);
  });

  testWidgets('cuenta habilitada puede seleccionar el modo repartidor', (
    tester,
  ) async {
    AppMode? selectedMode;
    await tester.pumpWidget(
      _app(canUseCourier: true, onModeChanged: (mode) => selectedMode = mode),
    );

    expect(find.text('Modo Repartidor'), findsNothing);
    await tester.tap(find.byTooltip('Abrir perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modo Repartidor'));
    await tester.pumpAndSettle();

    expect(selectedMode, AppMode.courier);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('el menú permite volver a Comprar desde Repartir', (
    tester,
  ) async {
    AppMode? selectedMode;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppModeBar(
            user: _user,
            mode: AppMode.courier,
            canUseCourier: true,
            onChanged: (mode) => selectedMode = mode,
            onLogout: () async {},
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Abrir perfil'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'Modo Repartidor'))
          .selected,
      isTrue,
    );
    await tester.tap(find.text('Modo Comprador'));
    await tester.pumpAndSettle();
    expect(selectedMode, AppMode.buying);
  });
}

Widget _app({
  required bool canUseCourier,
  ValueChanged<AppMode>? onModeChanged,
}) => MaterialApp(
  home: BuyerHomePage(
    user: _user,
    canUseCourier: canUseCourier,
    notice: null,
    onModeChanged: onModeChanged ?? (_) {},
    onLogout: () async {},
  ),
);

const _user = AuthUser(
  id: 'user-1',
  fullName: 'Andrea Rojas',
  email: 'andrea@aloe.ulima.edu.pe',
  roles: ['STUDENT'],
);
