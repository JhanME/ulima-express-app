import 'package:flutter/material.dart';

import '../../auth/domain/models/auth_session.dart';
import '../../auth/presentation/app_mode_switcher.dart';
import '../../auth/presentation/app_session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/presentation/view_state.dart';
import 'purchase_view_model.dart';
import 'purchase_content.dart';

class BuyerHomePage extends StatefulWidget {
  const BuyerHomePage({
    required this.user,
    required this.canUseCourier,
    required this.notice,
    required this.onModeChanged,
    required this.onLogout,
    this.purchase,
    super.key,
  });

  final AuthUser user;
  final bool canUseCourier;
  final String? notice;
  final ValueChanged<AppMode> onModeChanged;
  final Future<void> Function() onLogout;
  final PurchaseViewModel? purchase;

  @override
  State<BuyerHomePage> createState() => _BuyerHomePageState();
}

class _BuyerHomePageState extends State<BuyerHomePage> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => widget.purchase?.startPolling(),
      onHide: () => widget.purchase?.stopPolling(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = widget.purchase;
      vm?.startPolling();
      if (vm?.catalogState == ViewState.initial) vm?.showCafeterias();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    widget.purchase?.stopPolling();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.purchase;
    if (vm == null) return _buildPage(context, null);
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) => _buildPage(context, vm),
    );
  }

  Widget _buildPage(BuildContext context, PurchaseViewModel? vm) {
    final names = widget.user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((name) => name.isNotEmpty);
    final firstName = names.firstOrNull ?? 'estudiante';
    final initials = names.take(2).map((name) => name[0].toUpperCase()).join();

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            if (vm == null) return;
            switch (vm.screen) {
              case BuyerScreen.order:
                await vm.refreshOrder();
              case BuyerScreen.cart:
                await vm.showCart();
              case BuyerScreen.history:
                await vm.showHistory();
              case BuyerScreen.cafeterias:
                await vm.showCafeterias();
              case BuyerScreen.catalog:
                await vm.showCatalog(vm.catalog!.cafeteria.id);
              case BuyerScreen.product:
                await vm.showProduct(vm.product!.id);
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Modo comprador',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Hola, $firstName',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<_BuyerMenuAction>(
                    key: const Key('buyerMenu'),
                    tooltip: 'Opciones de cuenta',
                    onSelected: (action) async {
                      if (action == _BuyerMenuAction.logout) {
                        await widget.onLogout();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: _BuyerMenuAction.logout,
                        child: Row(
                          children: [
                            Icon(Icons.logout, size: 20),
                            SizedBox(width: 10),
                            Text('Cerrar sesión'),
                          ],
                        ),
                      ),
                    ],
                    child: CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.orangeSoft,
                      foregroundColor: AppColors.orange,
                      child: Text(
                        initials,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              AppModeSwitcher(
                mode: AppMode.buying,
                canUseCourier: widget.canUseCourier,
                onChanged: widget.onModeChanged,
              ),
              if (widget.notice != null) ...[
                const SizedBox(height: 14),
                _Notice(message: widget.notice!),
              ],
              const SizedBox(height: 22),
              if (vm != null) PurchaseContent(viewModel: vm),
            ],
          ),
        ),
      ),
      bottomNavigationBar: vm == null
          ? null
          : NavigationBar(
              selectedIndex: switch (vm.screen) {
                BuyerScreen.cart => 1,
                BuyerScreen.history || BuyerScreen.order => 2,
                _ => 0,
              },
              onDestinationSelected: (index) {
                switch (index) {
                  case 0:
                    vm.showCafeterias();
                  case 1:
                    vm.showCart();
                  case 2:
                    vm.showHistory();
                }
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  label: 'Inicio',
                ),
                NavigationDestination(
                  icon: Icon(Icons.shopping_cart_outlined),
                  label: 'Carrito',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  label: 'Pedidos',
                ),
              ],
            ),
    );
  }
}

enum _BuyerMenuAction { logout }

class _Notice extends StatelessWidget {
  const _Notice({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.orangeSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline, color: AppColors.orange),
        const SizedBox(width: 8),
        Expanded(child: Text(message)),
      ],
    ),
  );
}
