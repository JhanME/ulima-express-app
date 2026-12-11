import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/presentation/short_id.dart';
import '../../../core/presentation/view_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/domain/models/auth_session.dart';
import '../../auth/presentation/app_mode_bar.dart';
import '../../auth/presentation/app_session_controller.dart';
import '../../delivery/domain/models/delivery_models.dart';
import '../../delivery/presentation/delivery_offer_card.dart';
import '../../delivery/presentation/delivery_offers_view_model.dart';
import '../domain/models/courier_profile.dart';
import 'courier_home_view_model.dart';

class CourierHomePage extends StatefulWidget {
  const CourierHomePage({
    required this.user,
    required this.onModeChanged,
    required this.onOpenDelivery,
    required this.onLogout,
    this.onProfile,
    super.key,
  });
  final ValueChanged<AppMode> onModeChanged;
  final AuthUser user;
  final VoidCallback onOpenDelivery;
  final Future<void> Function() onLogout;
  final VoidCallback? onProfile;

  @override
  State<CourierHomePage> createState() => _CourierHomePageState();
}

class _CourierHomePageState extends State<CourierHomePage> {
  late final DeliveryOffersViewModel _offers = context
      .read<DeliveryOffersViewModel>();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => _offers.startPolling(),
      onHide: () => _offers.stopPolling(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _offers.startPolling();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _offers.stopPolling();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CourierHomeViewModel>();
    final offersVm = context.watch<DeliveryOffersViewModel>();
    return Scaffold(
      appBar: AppModeBar(
        user: widget.user,
        onLogout: widget.onLogout,
        onProfile: widget.onProfile,
        mode: AppMode.courier,
        canUseCourier: true,
        onChanged: widget.onModeChanged,
      ),
      body: SafeArea(child: _body(context, vm, offersVm)),
      bottomNavigationBar: const _CourierNavigation(),
    );
  }

  Widget _body(
    BuildContext context,
    CourierHomeViewModel vm,
    DeliveryOffersViewModel offersVm,
  ) {
    if (vm.state == ViewState.loading || vm.state == ViewState.initial) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(key: Key('courierLoading')),
            if (vm.reconnecting) ...[
              const SizedBox(height: 16),
              const Text('Reconectando…'),
            ],
          ],
        ),
      );
    }
    if (vm.state == ViewState.error || vm.profile == null) {
      return _ErrorState(
        message: vm.errorMessage ?? 'No pudimos cargar tu perfil.',
        onRetry: vm.load,
      );
    }

    final profile = vm.profile!;
    return RefreshIndicator(
      onRefresh: () => Future.wait([vm.load(), offersVm.load()]),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (vm.reconnecting || offersVm.reconnecting) ...[
            const _ReconnectingBanner(),
            const SizedBox(height: 12),
          ],
          _RoleHeader(profile: profile),
          const SizedBox(height: 20),
          _AvailabilityCard(
            profile: profile,
            updating: vm.isUpdatingAvailability,
            onChanged: (value) => _changeAvailability(context, value),
          ),
          if (vm.errorMessage != null) ...[
            const SizedBox(height: 10),
            _InlineError(vm.errorMessage!),
          ],
          const SizedBox(height: 16),
          const _DailySummary(),
          const SizedBox(height: 24),
          Text(
            'Ofertas disponibles',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          _OffersSection(
            viewModel: offersVm,
            onOpenDelivery: widget.onOpenDelivery,
          ),
          const SizedBox(height: 24),
          Text('Entrega activa', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (offersVm.activeDelivery case final delivery?)
            _ActiveDelivery(delivery: delivery, onTap: widget.onOpenDelivery)
          else
            const _EmptyDelivery(),
        ],
      ),
    );
  }

  Future<void> _changeAvailability(BuildContext context, bool value) async {
    if (value) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.location_on_outlined, color: AppColors.orange),
          title: const Text('Compartir ubicación temporal'),
          content: const Text(
            'Mientras estés disponible, UL Express usará tu ubicación para '
            'encontrar solicitudes cercanas. Dejará de compartirla cuando '
            'desactives tu disponibilidad.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Ahora no'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Aceptar y activar'),
            ),
          ],
        ),
      );
      if (accepted != true || !context.mounted) return;
    }
    await context.read<CourierHomeViewModel>().setAvailable(value);
  }
}

class _ReconnectingBanner extends StatelessWidget {
  const _ReconnectingBanner();

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: const ListTile(
      key: Key('courierReconnecting'),
      tileColor: AppColors.canvas,
      leading: Icon(Icons.sync, color: AppColors.muted),
      title: Text('Reconectando…'),
      subtitle: Text('Mantenemos tus datos mientras el servicio vuelve.'),
    ),
  );
}

class _OffersSection extends StatelessWidget {
  const _OffersSection({required this.viewModel, required this.onOpenDelivery});

  final DeliveryOffersViewModel viewModel;
  final VoidCallback onOpenDelivery;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    if (viewModel.message case final message?) {
      children.add(_OfferNotice(message: message));
      children.add(const SizedBox(height: 10));
    }
    if (viewModel.errorMessage case final error?) {
      children.add(_InlineError(error));
      children.add(const SizedBox(height: 10));
    }

    switch (viewModel.state) {
      case ViewState.initial:
      case ViewState.loading:
        children.add(const Center(child: CircularProgressIndicator()));
      case ViewState.empty:
        children.add(
          const _OfferNotice(
            message: 'No hay ofertas disponibles en este momento.',
          ),
        );
      case ViewState.error:
        children.add(
          OutlinedButton.icon(
            onPressed: viewModel.load,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar ofertas'),
          ),
        );
      case ViewState.success:
        // Offers leave the list after their grace period; the list can end
        // up empty without a reload.
        if (viewModel.offers.isEmpty) {
          children.add(
            const _OfferNotice(
              message: 'No hay ofertas disponibles en este momento.',
            ),
          );
        }
        children.addAll(
          viewModel.offers.map(
            (offer) => DeliveryOfferCard(
              offer: offer,
              remaining: viewModel.remaining(offer),
              expired: viewModel.isExpired(offer),
              isProcessing: viewModel.isProcessing(offer.id),
              onAccept: () async {
                // Tap 1: Aceptar. Tap 2: Confirmar in the dialog.
                final confirmed = await confirmOfferAcceptance(
                  context,
                  viewModel,
                  offer.id,
                );
                if (!confirmed || !context.mounted) return;
                final delivery = await viewModel.accept(offer.id);
                if (delivery != null && context.mounted) onOpenDelivery();
              },
              onReject: () => viewModel.reject(offer.id),
            ),
          ),
        );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _OfferNotice extends StatelessWidget {
  const _OfferNotice({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.orangeSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(message),
  );
}

class _ActiveDelivery extends StatelessWidget {
  const _ActiveDelivery({required this.delivery, required this.onTap});
  final Delivery delivery;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: AppColors.orangeBorder),
    ),
    child: ListTile(
      key: const Key('activeDelivery'),
      onTap: onTap,
      leading: const CircleAvatar(
        backgroundColor: AppColors.orangeSoft,
        foregroundColor: AppColors.orange,
        child: Icon(Icons.pedal_bike_rounded),
      ),
      title: Text('Pedido ${shortId(delivery.orderId)}'),
      subtitle: Text('${delivery.pickup.label} → ${delivery.dropoff.label}'),
      trailing: const Icon(Icons.chevron_right),
    ),
  );
}

class _RoleHeader extends StatelessWidget {
  const _RoleHeader({required this.profile});
  final CourierProfile profile;

  @override
  Widget build(BuildContext context) {
    final names = profile.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((name) => name.isNotEmpty);
    final firstName = names.firstOrNull ?? 'repartidor';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Modo repartidor',
          style: TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        const SizedBox(height: 3),
        Text(
          'Hola, $firstName',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ],
    );
  }
}

class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({
    required this.profile,
    required this.updating,
    required this.onChanged,
  });
  final CourierProfile profile;
  final bool updating;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final available = profile.availability == AvailabilityStatus.available;
    final busy = profile.availability == AvailabilityStatus.busy;
    final status = busy
        ? 'OCUPADO'
        : available
        ? 'DISPONIBLE'
        : 'NO DISPONIBLE';
    final accent = available ? AppColors.orange : AppColors.muted;
    return Semantics(
      button: true,
      toggled: available,
      label: 'Disponibilidad del repartidor: $status',
      child: Material(
        color: available ? AppColors.orangeSoft : AppColors.canvas,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: available ? AppColors.orangeBorder : AppColors.line,
          ),
        ),
        child: InkWell(
          key: const Key('availabilityCard'),
          borderRadius: BorderRadius.circular(18),
          onTap: busy || updating ? null : () => onChanged(!available),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.pedal_bike_rounded, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ESTADO ACTUAL',
                        style: TextStyle(fontSize: 9, color: AppColors.muted),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        status,
                        key: const Key('availabilityStatus'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        busy
                            ? 'Tienes una entrega activa'
                            : available
                            ? 'Recibirás solicitudes cercanas'
                            : 'No recibirás nuevas solicitudes',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (updating)
                  const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                else
                  Switch(value: available, onChanged: busy ? null : onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DailySummary extends StatelessWidget {
  const _DailySummary();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.line),
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RESUMEN DE HOY',
                  style: TextStyle(
                    color: AppColors.orange,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Tu actividad',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            Icon(Icons.today_outlined, color: AppColors.muted),
          ],
        ),
        SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _Stat('—', 'Entregas')),
            SizedBox(height: 36, child: VerticalDivider(color: AppColors.line)),
            Expanded(child: _Stat('—', 'Compensación')),
            SizedBox(height: 36, child: VerticalDivider(color: AppColors.line)),
            Expanded(child: _Stat('—', 'Valoración')),
          ],
        ),
      ],
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(fontSize: 9, color: AppColors.muted)),
    ],
  );
}

class _EmptyDelivery extends StatelessWidget {
  const _EmptyDelivery();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.line),
    ),
    child: const Column(
      children: [
        CircleAvatar(
          radius: 23,
          backgroundColor: AppColors.canvas,
          foregroundColor: AppColors.muted,
          child: Icon(Icons.pedal_bike_rounded),
        ),
        SizedBox(height: 10),
        Text(
          'No tienes una entrega activa',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 6),
        Text(
          'Mantente disponible y te avisaremos cuando haya una solicitud cerca.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, height: 1.5, color: AppColors.muted),
        ),
      ],
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.errorSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.error_outline, color: AppColors.error, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: AppColors.error, fontSize: 12),
          ),
        ),
      ],
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 54,
            color: AppColors.error,
          ),
          const SizedBox(height: 16),
          const Text(
            'No pudimos cargar tus repartos',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: onRetry,
            child: const Text('Intentar nuevamente'),
          ),
        ],
      ),
    ),
  );
}

class _CourierNavigation extends StatelessWidget {
  const _CourierNavigation();
  @override
  Widget build(BuildContext context) => NavigationBar(
    selectedIndex: 0,
    onDestinationSelected: (_) {},
    destinations: const [
      NavigationDestination(icon: Icon(Icons.pedal_bike), label: 'Repartos'),
      NavigationDestination(icon: Icon(Icons.history), label: 'Historial'),
      NavigationDestination(
        icon: Icon(Icons.notifications_outlined),
        label: 'Avisos',
      ),
    ],
  );
}
