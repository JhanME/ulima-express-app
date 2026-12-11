import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/presentation/short_id.dart';
import '../../../core/presentation/view_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/domain/models/auth_session.dart';
import '../../auth/presentation/app_mode_bar.dart';
import '../../auth/presentation/app_session_controller.dart';
import '../domain/models/delivery_models.dart';
import 'delivery_tracking_view_model.dart';
import 'service_instance_badge.dart';

class DeliveryTrackingPage extends StatelessWidget {
  const DeliveryTrackingPage({
    required this.user,
    required this.onLogout,
    this.onProfile,
    required this.onBack,
    required this.onModeChanged,
    required this.onFinished,
    this.showServiceConnection = true,
    super.key,
  });

  final VoidCallback onBack;
  final AuthUser user;
  final Future<void> Function() onLogout;
  final VoidCallback? onProfile;
  final ValueChanged<AppMode> onModeChanged;
  final VoidCallback onFinished;

  /// Periodic check of the instance that serves the tracking. Always on in
  /// the app; tests that count requests can turn it off.
  final bool showServiceConnection;

  @override
  Widget build(BuildContext context) {
    final appBar = AppModeBar(
      user: user,
      onLogout: onLogout,
      onProfile: onProfile,
      mode: AppMode.courier,
      canUseCourier: true,
      onChanged: onModeChanged,
    );
    final vm = context.watch<DeliveryTrackingViewModel>();
    final delivery = vm.delivery;
    if (delivery == null) {
      return Scaffold(
        appBar: appBar,
        body: const Center(child: Text('No hay entrega activa.')),
      );
    }

    return Scaffold(
      appBar: appBar,
      body: SafeArea(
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
                      'Pedido ${shortId(delivery.orderId)}',
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _StatusBadge(delivery.status),
                ],
              ),
              const SizedBox(height: 4),
              _DeliveryReference(deliveryId: delivery.id),
              if (showServiceConnection) ...[
                const SizedBox(height: 8),
                _ServiceConnection(
                  key: ValueKey(delivery.id),
                  checkInstance: () => vm.checkServiceInstance(delivery.id),
                ),
              ],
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
              if (vm.isReconnecting) ...[
                const SizedBox(height: 12),
                const Text('Reconectando…'),
              ] else if (vm.needsStatusCheck) ...[
                const SizedBox(height: 12),
                const _Feedback(
                  message: 'No pudimos confirmar el estado de la entrega.',
                  isError: true,
                ),
                OutlinedButton.icon(
                  onPressed: vm.isProcessing ? null : vm.retryStatusCheck,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Volver a consultar'),
                ),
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
                'Historial de cambios',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              // A reload keeps the last history on screen; the spinner only
              // appears while there is nothing to show yet.
              if (vm.tracking == null && vm.state == ViewState.loading)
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

class _ServiceConnection extends StatefulWidget {
  const _ServiceConnection({super.key, required this.checkInstance});

  final Future<String?> Function() checkInstance;

  @override
  State<_ServiceConnection> createState() => _ServiceConnectionState();
}

class _ServiceConnectionState extends State<_ServiceConnection> {
  static const _interval = Duration(seconds: 2);
  // A failover adds about one second to the first read: only a slower
  // answer is shown as a reconnection.
  static const _slowAfter = Duration(milliseconds: 1500);

  Timer? _nextCheck;
  Timer? _slowResponse;
  String? _instance;
  bool _connecting = true;

  @override
  void initState() {
    super.initState();
    unawaited(_check());
  }

  Future<void> _check() async {
    _slowResponse = Timer(_slowAfter, () {
      if (mounted && !_connecting) setState(() => _connecting = true);
    });
    try {
      final instance = await widget.checkInstance();
      if (!mounted) return;
      if (_connecting || instance != _instance) {
        setState(() {
          _instance = instance;
          _connecting = false;
        });
      }
    } on Object {
      if (mounted && !_connecting) setState(() => _connecting = true);
    } finally {
      _slowResponse?.cancel();
      if (mounted) {
        _nextCheck = Timer(_interval, () => unawaited(_check()));
      }
    }
  }

  @override
  void dispose() {
    _nextCheck?.cancel();
    _slowResponse?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ServiceInstanceBadge(instance: _instance, reconnecting: _connecting);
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
          onPressed: viewModel.canAct ? viewModel.markPickedUp : null,
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Confirmar recojo'),
        ),
      );
      actions.add(
        TextButton(
          onPressed: viewModel.canAct ? onAbandon : null,
          child: const Text('Abandonar entrega'),
        ),
      );
    } else if (status == DeliveryStatus.pickedUp) {
      actions.add(
        FilledButton.icon(
          key: const Key('startTripButton'),
          onPressed: viewModel.canStartTrip ? viewModel.startTrip : null,
          icon: const Icon(Icons.route_outlined),
          label: const Text('Iniciar traslado'),
        ),
      );
      actions.add(
        TextButton(
          onPressed: !viewModel.canAct ? null : onIncident,
          child: const Text('Reportar incidencia'),
        ),
      );
    } else if (status == DeliveryStatus.inTransit) {
      actions.add(
        FilledButton.icon(
          key: const Key('confirmOtpButton'),
          onPressed: viewModel.canAct ? onConfirm : null,
          icon: const Icon(Icons.password_outlined),
          label: const Text('Confirmar con OTP'),
        ),
      );
      actions.add(
        TextButton(
          onPressed: viewModel.canAct ? onIncident : null,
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
          leading: const Icon(Icons.location_on, color: AppColors.graphite),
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
        color: AppColors.orangeDark,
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
      color: isError ? AppColors.errorSoft : AppColors.orangeSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      message,
      style: TextStyle(color: isError ? AppColors.error : AppColors.orangeDark),
    ),
  );
}

/// Short code of the delivery with a button that copies the full ID, which
/// the buyer needs to link the tracking.
class _DeliveryReference extends StatelessWidget {
  const _DeliveryReference({required this.deliveryId});
  final String deliveryId;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox(width: 52),
      Text(
        'Entrega ${shortId(deliveryId)}',
        style: const TextStyle(color: AppColors.muted),
      ),
      IconButton(
        key: const Key('copyDeliveryId'),
        visualDensity: VisualDensity.compact,
        iconSize: 18,
        color: AppColors.muted,
        tooltip: 'Copiar ID de entrega',
        icon: const Icon(Icons.copy_rounded),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: deliveryId));
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ID de entrega copiado')),
          );
        },
      ),
    ],
  );
}

class _TrackingEventTile extends StatelessWidget {
  const _TrackingEventTile({required this.event});
  final TrackingEvent event;

  @override
  Widget build(BuildContext context) => ListTile(
    key: ValueKey('trackingEvent-${event.status.name}'),
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.check_circle_outline, color: AppColors.orange),
    title: Text(event.label),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          event.actorLabel ?? 'Actor no disponible',
          style: TextStyle(
            color: event.actorLabel == null ? AppColors.muted : null,
            fontStyle: event.actorLabel == null ? FontStyle.italic : null,
          ),
        ),
        Text(formatEventTime(event.occurredAt)),
      ],
    ),
  );
}

/// Date and time of a change in the phone's time zone, e.g.
/// `10/12/2026 16:05:00`. The server sends occurredAt in UTC.
@visibleForTesting
String formatEventTime(DateTime occurredAt) {
  final local = occurredAt.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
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
