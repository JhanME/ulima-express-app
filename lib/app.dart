import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/repositories/courier_role_repository.dart';
import 'features/auth/domain/repositories/mode_preference.dart'
    show ModePreference;
import 'features/auth/presentation/app_session_controller.dart';
import 'features/auth/presentation/auth_access_page.dart';
import 'features/auth/presentation/account_profile_page.dart';
import 'features/auth/presentation/courier_role_view_model.dart';
import 'features/buyer/presentation/buyer_home_page.dart';
import 'features/buyer/presentation/purchase_view_model.dart';
import 'features/buyer/domain/purchase_repository.dart';
import 'features/courier/domain/repositories/courier_repository.dart';
import 'features/courier/presentation/courier_home_page.dart';
import 'features/courier/presentation/courier_home_view_model.dart';
import 'features/delivery/domain/repositories/delivery_repository.dart';
import 'features/delivery/presentation/delivery_offers_view_model.dart';
import 'features/delivery/presentation/delivery_tracking_page.dart';
import 'features/delivery/presentation/delivery_tracking_view_model.dart';

class UlExpressApp extends StatelessWidget {
  const UlExpressApp({
    required this.authRepository,
    required this.courierRepository,
    required this.deliveryRepository,
    required this.purchaseRepository,
    required this.modePreference,
    required this.courierRoleRepository,
    super.key,
  });

  final AuthRepository authRepository;
  final CourierRepository courierRepository;
  final DeliveryRepository deliveryRepository;
  final PurchaseRepository purchaseRepository;
  final ModePreference modePreference;
  final CourierRoleRepository courierRoleRepository;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: authRepository),
        Provider<CourierRepository>.value(value: courierRepository),
        ChangeNotifierProvider(
          create: (_) => AppSessionController(
            authRepository,
            modePreference: modePreference,
          )..restore(),
        ),
      ],
      child: MaterialApp(
        title: 'UL Express',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: Consumer<AppSessionController>(
          builder: (context, controller, _) => switch (controller.state) {
            AppSessionState.checking => const _SessionLoadingPage(),
            AppSessionState.signedOut => AuthAccessPage(
              repository: authRepository,
              initialError: controller.notice,
              initialEmail: controller.loginEmailHint,
              onAuthenticated: (session) =>
                  unawaited(controller.accept(session)),
            ),
            AppSessionState.signedIn => _AuthenticatedShell(
              controller: controller,
              courierRepository: courierRepository,
              deliveryRepository: deliveryRepository,
              purchaseRepository: purchaseRepository,
              courierRoleRepository: courierRoleRepository,
            ),
          },
        ),
      ),
    );
  }
}

class _AuthenticatedShell extends StatefulWidget {
  const _AuthenticatedShell({
    required this.controller,
    required this.courierRepository,
    required this.deliveryRepository,
    required this.purchaseRepository,
    required this.courierRoleRepository,
  });

  final AppSessionController controller;
  final CourierRepository courierRepository;
  final DeliveryRepository deliveryRepository;
  final PurchaseRepository purchaseRepository;
  final CourierRoleRepository courierRoleRepository;

  @override
  State<_AuthenticatedShell> createState() => _AuthenticatedShellState();
}

class _AuthenticatedShellState extends State<_AuthenticatedShell> {
  late final CourierHomeViewModel _courierViewModel;
  late final DeliveryOffersViewModel _offersViewModel;
  late final DeliveryTrackingViewModel _trackingViewModel;
  late final PurchaseViewModel _purchaseViewModel;
  late final CourierRoleViewModel _courierRoleViewModel;
  bool _courierLoaded = false;
  bool _showTracking = false;
  bool _showProfile = false;

  @override
  void initState() {
    super.initState();
    _courierRoleViewModel = CourierRoleViewModel(
      widget.courierRoleRepository,
      widget.controller,
      widget.controller.session!,
    );
    unawaited(_courierRoleViewModel.initialize());
    _purchaseViewModel = PurchaseViewModel(
      widget.purchaseRepository,
      widget.deliveryRepository,
      buyerId: widget.controller.session!.user.id,
      onUnauthorized: () => widget.controller.invalidate(401),
    );
    _courierViewModel = CourierHomeViewModel(
      widget.courierRepository,
      onSessionInvalid: widget.controller.invalidate,
    );
    _offersViewModel = DeliveryOffersViewModel(
      widget.deliveryRepository,
      onSessionInvalid: widget.controller.invalidate,
    );
    _trackingViewModel = DeliveryTrackingViewModel(
      widget.deliveryRepository,
      onSessionInvalid: widget.controller.invalidate,
    );
  }

  void _setMode(AppMode mode) {
    unawaited(widget.controller.setMode(mode));
    if (widget.controller.mode == AppMode.courier) {
      unawaited(_loadCourierData());
    }
  }

  void _openProfile() {
    setState(() => _showProfile = true);
    unawaited(_courierRoleViewModel.refresh());
  }

  Future<void> _loadCourierData() async {
    if (_courierLoaded) return;
    _courierLoaded = true;
    await _courierViewModel.load();
    final activeDeliveryId = _courierViewModel.profile?.activeDeliveryId;
    if (activeDeliveryId != null &&
        _offersViewModel.activeDelivery == null &&
        mounted) {
      try {
        final delivery = await widget.deliveryRepository.getDelivery(
          activeDeliveryId,
        );
        if (mounted) _offersViewModel.restoreActiveDelivery(delivery);
      } on Object {
        // The profile and offers remain usable if active delivery recovery fails.
      }
    }
  }

  void _openDelivery() {
    final delivery = _offersViewModel.activeDelivery;
    if (delivery == null) return;
    setState(() => _showTracking = true);
    unawaited(_trackingViewModel.attach(delivery));
  }

  void _finishDelivery() {
    _offersViewModel.clearActiveDelivery();
    setState(() => _showTracking = false);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (_showProfile) {
      return ChangeNotifierProvider.value(
        value: _courierRoleViewModel,
        child: AccountProfilePage(
          user: controller.session!.user,
          onBack: () => setState(() => _showProfile = false),
        ),
      );
    }
    if (controller.mode == AppMode.buying) {
      return BuyerHomePage(
        purchase: _purchaseViewModel,
        user: controller.session!.user,
        canUseCourier: controller.canUseCourier,
        notice: controller.notice,
        onModeChanged: _setMode,
        onLogout: controller.signOut,
        onProfile: _openProfile,
      );
    }

    if (!_courierLoaded) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_loadCourierData()),
      );
    }

    if (_showTracking) {
      return ChangeNotifierProvider.value(
        value: _trackingViewModel,
        child: DeliveryTrackingPage(
          user: controller.session!.user,
          onLogout: controller.signOut,
          onProfile: _openProfile,
          onBack: () => setState(() => _showTracking = false),
          onModeChanged: _setMode,
          onFinished: _finishDelivery,
        ),
      );
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _courierViewModel),
        ChangeNotifierProvider.value(value: _offersViewModel),
      ],
      child: CourierHomePage(
        user: controller.session!.user,
        onModeChanged: _setMode,
        onOpenDelivery: _openDelivery,
        onLogout: controller.signOut,
        onProfile: _openProfile,
      ),
    );
  }

  @override
  void dispose() {
    _courierRoleViewModel.dispose();
    _purchaseViewModel.dispose();
    _courierViewModel.dispose();
    _offersViewModel.dispose();
    _trackingViewModel.dispose();
    super.dispose();
  }
}

class _SessionLoadingPage extends StatelessWidget {
  const _SessionLoadingPage();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image(
            image: AssetImage('assets/images/icono_ulimaexpress'),
            width: 144,
            height: 144,
            semanticLabel: 'UL Express',
          ),
          SizedBox(height: 20),
          SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              key: Key('sessionLoading'),
              strokeWidth: 2,
            ),
          ),
        ],
      ),
    ),
  );
}
