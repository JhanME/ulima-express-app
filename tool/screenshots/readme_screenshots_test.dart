// Generates the README screenshots in docs/screenshots/ from the real pages,
// fed with demo data instead of the backend:
//
//   flutter test tool/screenshots/readme_screenshots_test.dart
//
// It lives outside test/ so `flutter test` does not run it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ulimaespress/core/theme/app_theme.dart';
import 'package:ulimaespress/features/auth/domain/models/auth_session.dart';
import 'package:ulimaespress/features/auth/domain/repositories/auth_repository.dart';
import 'package:ulimaespress/features/auth/domain/models/user_profile.dart';
import 'package:ulimaespress/features/auth/domain/repositories/courier_role_repository.dart';
import 'package:ulimaespress/features/auth/presentation/account_profile_page.dart';
import 'package:ulimaespress/features/auth/presentation/app_session_controller.dart';
import 'package:ulimaespress/features/auth/presentation/auth_access_view_model.dart';
import 'package:ulimaespress/features/auth/presentation/auth_account_form.dart';
import 'package:ulimaespress/features/auth/presentation/courier_role_view_model.dart';
import 'package:ulimaespress/features/auth/presentation/login_page.dart';
import 'package:ulimaespress/features/auth/presentation/login_view_model.dart';
import 'package:ulimaespress/features/buyer/domain/purchase.dart';
import 'package:ulimaespress/features/buyer/domain/purchase_repository.dart';
import 'package:ulimaespress/features/buyer/presentation/buyer_home_page.dart';
import 'package:ulimaespress/features/buyer/presentation/purchase_view_model.dart';
import 'package:ulimaespress/features/courier/domain/models/courier_profile.dart';
import 'package:ulimaespress/features/courier/domain/repositories/courier_repository.dart';
import 'package:ulimaespress/features/courier/presentation/courier_home_page.dart';
import 'package:ulimaespress/features/courier/presentation/courier_home_view_model.dart';
import 'package:ulimaespress/features/delivery/domain/models/delivery_models.dart';
import 'package:ulimaespress/features/delivery/domain/repositories/delivery_repository.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_offers_view_model.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_tracking_page.dart';
import 'package:ulimaespress/features/delivery/presentation/delivery_tracking_view_model.dart';
import 'package:ulimaespress/features/delivery/presentation/service_instance_badge.dart';

const _logicalSize = Size(390, 844);
const _pixelRatio = 2.0;
const _outDir = 'docs/screenshots';

void main() {
  setUpAll(_loadFonts);

  // --- Cuenta -------------------------------------------------------------

  testWidgets('login', (tester) async {
    final vm = LoginViewModel(_NoAuth());
    await _shoot(
      tester,
      'cuenta-login',
      ChangeNotifierProvider.value(
        value: vm,
        child: const LoginPage(initialEmail: 'andrea@aloe.ulima.edu.pe'),
      ),
    );
  });

  testWidgets('registro', (tester) async {
    final vm = _access(AuthScreen.register);
    await _shoot(
      tester,
      'cuenta-registro',
      AuthAccountForm(model: vm, codeRevision: 0),
      act: (tester) async {
        await _type(tester, 'authFullName', 'Andrea Rojas');
        await _type(tester, 'authEmail', 'andrea@aloe.ulima.edu.pe');
        await _type(tester, 'authPassword', 'Campus2026!');
        await _type(tester, 'authConfirmation', 'Campus2026!');
      },
    );
  });

  testWidgets('verificación', (tester) async {
    final vm = _access(AuthScreen.verify)
      ..notice = 'Te enviamos un código de verificación.';
    await _shoot(
      tester,
      'cuenta-verificacion',
      AuthAccountForm(model: vm, codeRevision: 0),
      act: (tester) => _type(tester, 'authCode', '482915'),
    );
  });

  testWidgets('recuperar contraseña', (tester) async {
    final vm = _access(AuthScreen.forgot);
    await _shoot(
      tester,
      'cuenta-recuperar',
      AuthAccountForm(model: vm, codeRevision: 0),
    );
  });

  testWidgets('nueva contraseña', (tester) async {
    final vm = _access(AuthScreen.reset)
      ..notice = 'Si la cuenta existe, enviaremos un código a ese correo.';
    await _shoot(
      tester,
      'cuenta-nueva-contrasena',
      AuthAccountForm(model: vm, codeRevision: 0),
      act: (tester) async {
        await _type(tester, 'authCode', '731204');
        await _type(tester, 'authPassword', 'Campus2026!');
        await _type(tester, 'authConfirmation', 'Campus2026!');
      },
    );
  });

  testWidgets('menú de cuenta', (tester) async {
    final vm = await _buyerAt((_) async {});
    await _shoot(
      tester,
      'cuenta-menu',
      _buyer(vm),
      act: (tester) => _tap(tester, const Key('profileButton')),
    );
  });

  testWidgets('perfil: solicitar ser repartidor', (tester) async {
    final controller = AppSessionController(_NoAuth());
    addTearDown(controller.dispose);
    const session = AuthSession(accessToken: 'demo', user: _studentUser);
    await controller.accept(session);
    final vm = CourierRoleViewModel(_CourierRoles(), controller, session);
    addTearDown(vm.dispose);
    await _shoot(
      tester,
      'cuenta-perfil',
      ChangeNotifierProvider.value(
        value: vm,
        child: AccountProfilePage(user: _studentUser, onBack: () {}),
      ),
    );
  });

  // --- Comprador ----------------------------------------------------------

  testWidgets('cafeterías', (tester) async {
    final vm = await _buyerAt((_) async {});
    await _shoot(tester, 'comprador-cafeterias', _buyer(vm));
  });

  testWidgets('catálogo', (tester) async {
    final vm = await _buyerAt((vm) => vm.showCatalog('caf-central'));
    await _shoot(tester, 'comprador-catalogo', _buyer(vm));
  });

  testWidgets('producto', (tester) async {
    final vm = await _buyerAt((vm) async {
      await vm.showCatalog('caf-central');
      await vm.showProduct('prd-triple');
    });
    await _shoot(tester, 'comprador-producto', _buyer(vm));
  });

  testWidgets('carrito', (tester) async {
    final vm = await _buyerAt((vm) async {
      await vm.showCart();
      vm.selectPoint('pt-v305');
    });
    await _shoot(tester, 'comprador-carrito', _buyer(vm));
  });

  testWidgets('pago', (tester) async {
    final vm = await _buyerAt((vm) async {
      await vm.showOrder(_orderId);
      vm.openPayment();
    });
    await _shoot(tester, 'comprador-pago', _buyer(vm));
  });

  testWidgets('pago confirmado', (tester) async {
    final vm = await _buyerAt((vm) async {
      await vm.showOrder(_orderId);
      vm.paymentStep = PaymentStep.confirmed;
    }, orderStatus: 'PAGADO');
    await _shoot(tester, 'comprador-pago-confirmado', _buyer(vm));
  });

  testWidgets('mis pedidos', (tester) async {
    final vm = await _buyerAt((vm) => vm.showHistory());
    await _shoot(tester, 'comprador-pedidos', _buyer(vm));
  });

  testWidgets('seguimiento', (tester) async {
    final vm = await _buyerAt(
      (vm) => vm.showOrder(_orderId),
      orderStatus: 'LISTO_PARA_REPARTO',
    );
    await _shoot(tester, 'comprador-seguimiento', _buyer(vm));
  });

  // --- Repartidor ---------------------------------------------------------

  testWidgets('disponibilidad', (tester) async {
    final home = await _courierHome(AvailabilityStatus.unavailable);
    await _shoot(
      tester,
      'repartidor-disponibilidad',
      home,
      act: (tester) => _tap(tester, const Key('availabilityCard')),
    );
  });

  testWidgets('ofertas', (tester) async {
    final home = await _courierHome(AvailabilityStatus.available);
    await _shoot(tester, 'repartidor-ofertas', home);
  });

  testWidgets('confirmar oferta', (tester) async {
    final home = await _courierHome(AvailabilityStatus.available);
    await _shoot(
      tester,
      'repartidor-confirmar-oferta',
      home,
      act: (tester) => _tap(tester, const Key('accept-offer-1')),
    );
  });

  testWidgets('entrega activa', (tester) async {
    await _shoot(tester, 'repartidor-entrega', await _tracking());
  });

  testWidgets('confirmar con OTP', (tester) async {
    await _shoot(
      tester,
      'repartidor-otp',
      await _tracking(),
      act: (tester) async {
        await _tap(tester, const Key('confirmOtpButton'));
        await _type(tester, 'otpField', '482915');
      },
    );
  });
}

AuthAccessViewModel _access(AuthScreen screen) {
  final vm = AuthAccessViewModel(_NoAuth())
    ..go(screen, address: 'andrea@aloe.ulima.edu.pe');
  addTearDown(vm.dispose);
  return vm;
}

Future<Widget> _courierHome(AvailabilityStatus availability) async {
  final offers = DeliveryOffersViewModel(_Deliveries(), now: () => _now);
  final courier = CourierHomeViewModel(_Couriers(availability));
  addTearDown(offers.dispose);
  addTearDown(courier.dispose);
  await courier.load();
  await offers.load();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: courier),
      ChangeNotifierProvider.value(value: offers),
    ],
    child: CourierHomePage(
      user: _courierUser,
      onModeChanged: (_) {},
      onOpenDelivery: () {},
      onLogout: () async {},
    ),
  );
}

Future<Widget> _tracking() async {
  final vm = DeliveryTrackingViewModel(_Deliveries());
  addTearDown(vm.dispose);
  await vm.attach(_delivery(DeliveryStatus.inTransit));
  return ChangeNotifierProvider.value(
    value: vm,
    child: DeliveryTrackingPage(
      user: _courierUser,
      onLogout: () async {},
      onBack: () {},
      onModeChanged: (_) {},
      onFinished: () {},
    ),
  );
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// Types into a field and leaves it unfocused, as after closing the keyboard.
Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

// --- Capture -------------------------------------------------------------

Future<void> _loadFonts() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$fonts/$name').readAsBytes());

  final roboto = FontLoader('Roboto');
  for (final weight in ['light', 'regular', 'medium', 'bold', 'black']) {
    roboto.addFont(read('roboto-$weight.ttf'));
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(read('materialicons-regular.otf'))).load();
}

Future<void> _shoot(
  WidgetTester tester,
  String name,
  Widget home, {
  Future<void> Function(WidgetTester tester)? act,
}) async {
  tester.view.physicalSize = _logicalSize * _pixelRatio;
  tester.view.devicePixelRatio = _pixelRatio;
  addTearDown(tester.view.reset);

  final boundary = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme,
        home: home,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  if (act != null) await act(tester);

  // Asset images decode outside the fake clock.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      final image = element.widget as Image;
      await precacheImage(image.image, element);
    }
  });
  await tester.pump(const Duration(milliseconds: 300));

  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: _pixelRatio);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
  });

  // Unmount so the pages stop their polling timers.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

/// The app theme, with Roboto named in the filled-button text style. That
/// style has no family: Android falls back to Roboto, but the test engine
/// falls back to a font that draws boxes.
final _theme = () {
  final theme = AppTheme.light;
  final style = theme.filledButtonTheme.style!;
  final text = style.textStyle!.resolve(const {})!;
  return theme.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: style.copyWith(
        textStyle: WidgetStatePropertyAll(text.copyWith(fontFamily: 'Roboto')),
      ),
    ),
  );
}();

// --- Demo data -----------------------------------------------------------

final _now = DateTime.now().toUtc();
const _orderId = 'ord-43b359df-1f52-4937-943c-ec9b76dad52b';
const _deliveryId = 'dlv-daef1321-a2dd-4209-9008-079c9ec3e2e8';

const _buyerUser = AuthUser(
  id: 'buyer-1',
  fullName: 'Andrea Rojas',
  email: 'andrea@aloe.ulima.edu.pe',
  roles: ['STUDENT', 'COURIER'],
);

const _studentUser = AuthUser(
  id: 'buyer-1',
  fullName: 'Andrea Rojas',
  email: 'andrea@aloe.ulima.edu.pe',
  roles: ['STUDENT'],
  courierEnabled: false,
);

const _courierUser = AuthUser(
  id: 'courier-user-1',
  fullName: 'Alex Mocaico',
  email: 'alex@aloe.ulima.edu.pe',
  roles: ['STUDENT', 'COURIER'],
);

PurchaseViewModel _purchase({String orderStatus = 'PENDIENTE_PAGO'}) {
  final vm = PurchaseViewModel(
    _Purchases(orderStatus),
    _Deliveries(),
    buyerId: _buyerUser.id,
    onUnauthorized: () async {},
  );
  addTearDown(vm.dispose);
  return vm;
}

/// The buyer page loads the cafeterias on its first frame when nothing was
/// loaded yet, so every buyer screen starts there.
Future<PurchaseViewModel> _buyerAt(
  Future<void> Function(PurchaseViewModel vm) go, {
  String orderStatus = 'PENDIENTE_PAGO',
}) async {
  final vm = _purchase(orderStatus: orderStatus);
  await vm.showCafeterias();
  await go(vm);
  return vm;
}

Widget _buyer(PurchaseViewModel vm) => BuyerHomePage(
  user: _buyerUser,
  canUseCourier: true,
  notice: null,
  onModeChanged: (_) {},
  onLogout: () async {},
  purchase: vm,
);

const _central = (
  id: 'caf-central',
  name: 'Cafetería Central',
  building: 'Edificio F',
  open: true,
);
const _norte = (
  id: 'caf-norte',
  name: 'Cafetería Norte',
  building: 'Pabellón N',
  open: true,
);

const _products = <Product>[
  (
    id: 'prd-cafe-americano',
    name: 'Café americano',
    categoryId: 'bebidas',
    description: 'Café pasado de origen peruano, 12 oz.',
    imageUrl: null,
    price: 650,
    sellable: true,
  ),
  (
    id: 'prd-jugo-naranja',
    name: 'Jugo de naranja',
    categoryId: 'bebidas',
    description: 'Exprimido al momento, sin azúcar añadida.',
    imageUrl: null,
    price: 800,
    sellable: true,
  ),
  (
    id: 'prd-triple',
    name: 'Sándwich triple',
    categoryId: 'comidas',
    description: 'Pan de molde, palta, tomate y huevo.',
    imageUrl: null,
    price: 950,
    sellable: true,
  ),
  (
    id: 'prd-empanada-agotada',
    name: 'Empanada de carne',
    categoryId: 'comidas',
    description: 'Horneada, con relleno jugoso.',
    imageUrl: null,
    price: 700,
    sellable: false,
  ),
  (
    id: 'prd-alfajor',
    name: 'Alfajor de manjar',
    categoryId: 'postres',
    description: 'Clásico alfajor con manjar blanco.',
    imageUrl: null,
    price: 450,
    sellable: true,
  ),
];

class _Purchases implements PurchaseRepository {
  _Purchases(this.orderStatus);
  final String orderStatus;

  @override
  Future<List<Cafeteria>> cafeterias() async => const [_central, _norte];

  @override
  Future<Catalog> catalog(String cafeteriaId) async => (
    cafeteria: _central,
    categories: const [
      (id: 'bebidas', name: 'Bebidas'),
      (id: 'comidas', name: 'Comidas'),
      (id: 'postres', name: 'Postres'),
    ],
    products: _products,
  );

  @override
  Future<Cart> cart() async => (
    cafeteriaId: 'caf-central',
    items: const <CartItem>[
      (
        id: 'item-1',
        productId: 'prd-cafe-americano',
        name: 'Café americano',
        quantity: 2,
        total: 1300,
        sellable: true,
      ),
      (
        id: 'item-2',
        productId: 'prd-triple',
        name: 'Sándwich triple',
        quantity: 1,
        total: 950,
        sellable: true,
      ),
    ],
    total: 2250,
  );

  @override
  Future<List<DeliveryPoint>> points() async => const [
    (id: 'pt-v305', label: 'Pabellón V · Aula V-305'),
    (id: 'pt-biblio', label: 'Biblioteca · Ingreso principal'),
  ];

  @override
  Future<Product> product(String id) async =>
      _products.firstWhere((product) => product.id == id);

  @override
  Future<List<Order>> history() async => [
    (
      id: _orderId,
      buyerId: _buyerUser.id,
      status: 'LISTO_PARA_REPARTO',
      total: 2250,
      deliveryCode: '482915',
      deliveryId: _deliveryId,
    ),
    (
      id: 'ord-9f02c7aa-5d1e-4b8a-a1f3-62c0e4d7b915',
      buyerId: _buyerUser.id,
      status: 'EN_PREPARACION',
      total: 1450,
      deliveryCode: null,
      deliveryId: null,
    ),
    (
      id: 'ord-1c7e5b20-8a34-4f6d-9e21-d0b8a3f4c612',
      buyerId: _buyerUser.id,
      status: 'COMPLETADO',
      total: 800,
      deliveryCode: null,
      deliveryId: null,
    ),
    (
      id: 'ord-e4a18d93-27bf-4c05-b6d8-7f3a9c2e1b40',
      buyerId: _buyerUser.id,
      status: 'COMPLETADO',
      total: 1600,
      deliveryCode: null,
      deliveryId: null,
    ),
  ];

  @override
  Future<Order> order(String id) async => (
    id: _orderId,
    buyerId: _buyerUser.id,
    status: orderStatus,
    total: 2250,
    deliveryCode: orderStatus == 'PENDIENTE_PAGO' ? null : '482915',
    deliveryId: orderStatus == 'PENDIENTE_PAGO' ? null : _deliveryId,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

const _pickup = DeliveryPlace(
  label: 'Cafetería Central',
  building: 'Edificio F',
  latitude: -12.08,
  longitude: -76.97,
);
const _dropoff = DeliveryPlace(
  label: 'Aula V-305',
  building: 'Pabellón V',
  latitude: -12.09,
  longitude: -76.98,
);

Delivery _delivery(DeliveryStatus status) => Delivery(
  id: _deliveryId,
  orderId: _orderId,
  courierId: 'courier-1',
  status: status,
  pickup: _pickup,
  dropoff: _dropoff,
  assignedAt: _now.subtract(const Duration(minutes: 9)),
  updatedAt: _now,
);

class _Deliveries implements DeliveryRepository {
  @override
  Future<List<DeliveryOffer>> getOffers() async => [
    DeliveryOffer(
      id: 'offer-1',
      orderId: _orderId,
      pickup: _pickup,
      dropoff: _dropoff,
      distanceMeters: 620,
      estimatedMinutes: 9,
      compensation: const Money(amount: 3.5, currency: 'PEN'),
      status: OfferStatus.pending,
      expiresAt: _now.add(const Duration(minutes: 1, seconds: 42)),
      roundNumber: 1,
    ),
    DeliveryOffer(
      id: 'offer-2',
      orderId: 'ord-7c21a0e4-90b1-4a55-8f0e-3b6f1c2d9e77',
      pickup: const DeliveryPlace(
        label: 'Cafetería Norte',
        building: 'Pabellón N',
        latitude: -12.08,
        longitude: -76.97,
      ),
      dropoff: const DeliveryPlace(
        label: 'Biblioteca',
        building: 'Edificio B',
        latitude: -12.09,
        longitude: -76.98,
      ),
      distanceMeters: 410,
      estimatedMinutes: 6,
      compensation: const Money(amount: 2.8, currency: 'PEN'),
      status: OfferStatus.pending,
      expiresAt: _now.add(const Duration(minutes: 4, seconds: 10)),
    ),
  ];

  @override
  Future<DeliveryTracking> getTracking(String deliveryId) async =>
      DeliveryTracking(
        deliveryId: _deliveryId,
        status: DeliveryStatus.inTransit,
        serviceInstance: ServiceInstanceBadge.primary,
        events: [
          TrackingEvent(
            status: DeliveryStatus.assigned,
            occurredAt: _now.subtract(const Duration(minutes: 9)),
            label: 'Repartidor asignado',
            actorLabel: 'Alex Mocaico (repartidor)',
          ),
          TrackingEvent(
            status: DeliveryStatus.pickedUp,
            occurredAt: _now.subtract(const Duration(minutes: 5)),
            label: 'Pedido recogido',
            actorLabel: 'Alex Mocaico (repartidor)',
          ),
          TrackingEvent(
            status: DeliveryStatus.inTransit,
            occurredAt: _now.subtract(const Duration(minutes: 2)),
            label: 'En camino al destino',
            actorLabel: 'Alex Mocaico (repartidor)',
          ),
        ],
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Couriers implements CourierRepository {
  _Couriers(this.availability);
  final AvailabilityStatus availability;

  @override
  Future<CourierProfile> getProfile() async => CourierProfile(
    id: 'courier-1',
    userId: 'courier-user-1',
    fullName: 'Alex Mocaico',
    enabled: true,
    availability: availability,
    locationConsent: availability == AvailabilityStatus.available,
  );

  @override
  Future<CourierProfile> updateAvailability({
    required CourierProfile currentProfile,
    required AvailabilityStatus availability,
    required bool locationConsent,
  }) async => currentProfile;
}

class _NoAuth implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _CourierRoles implements CourierRoleRepository {
  @override
  Future<CourierRoleRequest?> readPending(String userId) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
