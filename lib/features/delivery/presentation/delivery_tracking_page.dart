import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/presentation/view_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/app_mode_switcher.dart';
import '../../auth/presentation/app_session_controller.dart';
import '../domain/models/delivery_models.dart';
import 'delivery_tracking_view_model.dart';

class DeliveryTrackingPage extends StatelessWidget {
  const DeliveryTrackingPage({
    required this.onBack,
    required this.onModeChanged,
    required this.onFinished,
    super.key,
  });

  final VoidCallback onBack;
  final ValueChanged<AppMode> onModeChanged;
  final VoidCallback onFinished;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DeliveryTrackingViewModel>();
    final delivery = vm.delivery;
    if (delivery == null) {
      return const Scaffold(
        body: Center(child: Text('No hay entrega activa.')),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: AppModeSwitcher(
                mode: AppMode.courier,
                canUseCourier: true,
                onChanged: onModeChanged,
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: vm.loadTracking,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          key: const Key('backToCourierHome'),
                          onPressed: onBack,
                          icon: const Icon(Icons.arrow_back),
                          tooltip: 'Volver a repartos',
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Entrega ${delivery.orderId}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        _StatusBadge(delivery.status),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SelectableText('ID de entrega: ${delivery.id}'),
                    const SizedBox(height: 8),
                    _RouteCard(delivery: delivery),
                    if (vm.successMessage case final message?) ...[
                      const SizedBox(height: 12),
                      _Feedback(message: message, isError: false),
                    ],
                    if (vm.errorMessage case final error?) ...[
                      const SizedBox(height: 12),
                      _Feedback(message: error, isError: true),
                    ],
                    const SizedBox(height: 18),
                    _DeliveryActions(
                      viewModel: vm,
                      onAbandon: () => _showAbandonment(context, vm),
                      onIncident: () => _showIncident(context, vm),
                      onConfirm: () => _showOtp(context, vm),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Seguimiento',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    if (vm.state == ViewState.loading)
                      const Center(child: CircularProgressIndicator())
                    else if (vm.tracking == null)
                      OutlinedButton.icon(
                        onPressed: vm.loadTracking,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Cargar seguimiento'),
                      )
                    else
                      ...vm.tracking!.events.map(
                        (event) => _TrackingEventTile(event: event),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showOtp(
    BuildContext context,
    DeliveryTrackingViewModel vm,
  ) async {
    var otp = '';
    final submitted = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirmar entrega'),
        content: TextField(
          key: const Key('otpField'),
          onChanged: (value) => otp = value,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: 'Código OTP'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, otp),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (submitted != null && context.mounted) {
      await vm.confirmOtp(submitted);
    }
  }

  Future<void> _showAbandonment(
    BuildContext context,
    DeliveryTrackingViewModel vm,
  ) async {
    var reason = AbandonmentReason.emergency;
    var notes = '';
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Abandonar entrega'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<AbandonmentReason>(
                initialValue: reason,
                items: AbandonmentReason.values
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(_abandonmentLabel(value)),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => reason = value ?? reason),
                decoration: const InputDecoration(labelText: 'Motivo'),
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (value) => notes = value,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Notas'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirmar abandono'),
            ),
          ],
        ),
      ),
    );
    if (submitted != true || !context.mounted) return;
    final accepted = await vm.abandon(reason: reason, notes: notes);
    if (accepted) onFinished();
  }

  Future<void> _showIncident(
    BuildContext context,
    DeliveryTrackingViewModel vm,
  ) async {
    var type = IncidentType.other;
    var description = '';
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Reportar incidencia'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<IncidentType>(
                initialValue: type,
                items: IncidentType.values
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(_incidentLabel(value)),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => type = value ?? type),
                decoration: const InputDecoration(labelText: 'Tipo'),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('incidentDescription'),
                onChanged: (value) => description = value,
                minLines: 2,
                maxLines: 4,
                maxLength: 1000,
                decoration: const InputDecoration(labelText: 'Descripción'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Enviar'),
            ),
          ],
        ),
      ),
    );
    if (submitted == true && context.mounted) {
      await vm.reportIncident(type: type, description: description);
    }
  }
}

class _DeliveryActions extends StatelessWidget {
  const _DeliveryActions({
    required this.viewModel,
    required this.onAbandon,
    required this.onIncident,
    required this.onConfirm,
  });

  final DeliveryTrackingViewModel viewModel;
  final VoidCallback onAbandon;
  final VoidCallback onIncident;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final status = viewModel.delivery!.status;
    final actions = <Widget>[];
    if (status == DeliveryStatus.assigned) {
      actions.add(
        FilledButton.icon(
          key: const Key('pickupButton'),
          onPressed: viewModel.isProcessing ? null : viewModel.markPickedUp,
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Confirmar recojo'),
        ),
      );
      actions.add(
        TextButton(
          onPressed: viewModel.isProcessing ? null : onAbandon,
          child: const Text('Abandonar entrega'),
        ),
      );
    } else if (status == DeliveryStatus.pickedUp) {
      actions.add(
        FilledButton.icon(
          key: const Key('startTripButton'),
          onPressed: viewModel.isProcessing ? null : viewModel.startTrip,
          icon: const Icon(Icons.route_outlined),
          label: const Text('Iniciar traslado'),
        ),
      );
      actions.add(
        TextButton(
          onPressed: viewModel.isProcessing ? null : onIncident,
          child: const Text('Reportar incidencia'),
        ),
      );
    } else if (status == DeliveryStatus.inTransit) {
      actions.add(
        FilledButton.icon(
          key: const Key('confirmOtpButton'),
          onPressed: viewModel.isProcessing ? null : onConfirm,
          icon: const Icon(Icons.password_outlined),
          label: const Text('Confirmar con OTP'),
        ),
      );
      actions.add(
        TextButton(
          onPressed: viewModel.isProcessing ? null : onIncident,
          child: const Text('Reportar incidencia'),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: actions,
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.delivery});
  final Delivery delivery;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.line),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.storefront, color: AppColors.orange),
          title: Text(delivery.pickup.label),
          subtitle: Text(delivery.pickup.building),
        ),
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.location_on, color: AppColors.success),
          title: Text(delivery.dropoff.label),
          subtitle: Text(delivery.dropoff.building),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.status);
  final DeliveryStatus status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.orangeSoft,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      _statusLabel(status),
      style: const TextStyle(
        color: AppColors.orange,
        fontWeight: FontWeight.w700,
        fontSize: 11,
      ),
    ),
  );
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.message, required this.isError});
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: isError ? AppColors.errorSoft : AppColors.successSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      message,
      style: TextStyle(color: isError ? AppColors.error : AppColors.success),
    ),
  );
}

class _TrackingEventTile extends StatelessWidget {
  const _TrackingEventTile({required this.event});
  final TrackingEvent event;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.check_circle_outline, color: AppColors.success),
    title: Text(event.label),
    subtitle: Text(event.occurredAt.toLocal().toString()),
  );
}

String _statusLabel(DeliveryStatus status) => switch (status) {
  DeliveryStatus.searchingCourier => 'BUSCANDO',
  DeliveryStatus.assigned => 'ASIGNADO',
  DeliveryStatus.pickedUp => 'RECOGIDO',
  DeliveryStatus.inTransit => 'EN CAMINO',
  DeliveryStatus.delivered => 'ENTREGADO',
  DeliveryStatus.noCourier => 'SIN REPARTIDOR',
  DeliveryStatus.incident => 'EN INCIDENCIA',
  DeliveryStatus.cancelled => 'CANCELADO',
};

String _abandonmentLabel(AbandonmentReason reason) => switch (reason) {
  AbandonmentReason.emergency => 'Emergencia',
  AbandonmentReason.vehicleIssue => 'Problema con el vehículo',
  AbandonmentReason.personal => 'Motivo personal',
  AbandonmentReason.other => 'Otro',
};

String _incidentLabel(IncidentType type) => switch (type) {
  IncidentType.accident => 'Accidente',
  IncidentType.orderDamaged => 'Pedido dañado',
  IncidentType.customerUnavailable => 'Cliente no disponible',
  IncidentType.security => 'Seguridad',
  IncidentType.other => 'Otro',
};
