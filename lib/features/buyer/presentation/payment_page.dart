import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'purchase_view_model.dart';

class PaymentPage extends StatelessWidget {
  const PaymentPage({required this.viewModel, super.key});

  final PurchaseViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final step = vm.paymentStep;
    final choosing = step == PaymentStep.method;
    final total = 'S/ ${(vm.order!.total / 100).toStringAsFixed(2)}';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) vm.closePayment();
      },
      child: Scaffold(
        appBar: choosing
            ? AppBar(
                leading: BackButton(onPressed: vm.closePayment),
                title: const Text('Método de pago'),
                centerTitle: true,
              )
            : null,
        body: SafeArea(
          child: switch (step) {
            PaymentStep.processing => const _PaymentStatus(confirmed: false),
            PaymentStep.confirmed => _PaymentStatus(
              confirmed: true,
              onViewOrder: vm.closePayment,
            ),
            _ => ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text('Selecciona cómo quieres pagar $total.'),
                const SizedBox(height: 16),
                for (final method in DemoPaymentMethod.values)
                  _MethodOption(
                    method: method,
                    selected: vm.paymentMethod == method,
                    onTap: () => vm.selectPaymentMethod(method),
                  ),
                const SizedBox(height: 8),
                const ListTile(
                  leading: Icon(Icons.lock_outline, color: AppColors.muted),
                  title: Text('Pago de prueba'),
                  subtitle: Text(
                    'No se solicitan datos ni se realiza un cobro real.',
                  ),
                  tileColor: AppColors.canvas,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                ),
                if (vm.error case final error?) ...[
                  const SizedBox(height: 16),
                  Text(error, style: const TextStyle(color: AppColors.error)),
                ],
                TextButton(
                  onPressed: vm.busy
                      ? null
                      : () => vm.submitPayment(decline: true),
                  child: const Text('Simular pago rechazado'),
                ),
              ],
            ),
          },
        ),
        bottomNavigationBar: choosing
            ? SafeArea(
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: vm.busy ? null : vm.submitPayment,
                  child: const Text('Confirmar e iniciar pago'),
                ),
              )
            : null,
      ),
    );
  }
}

class _MethodOption extends StatelessWidget {
  const _MethodOption({
    required this.method,
    required this.selected,
    required this.onTap,
  });

  final DemoPaymentMethod method;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, subtitle, asset) = switch (method) {
      DemoPaymentMethod.yape => ('Yape', 'Pago desde tu app', 'yape'),
      DemoPaymentMethod.plin => ('Plin', 'Pago desde tu app', 'plin'),
      DemoPaymentMethod.card => ('Tarjeta', 'Crédito o débito', 'cards'),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected ? AppColors.orangeSoft : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected ? AppColors.orange : AppColors.line,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            onTap: onTap,
            minTileHeight: 72,
            leading: Image.asset(
              'assets/images/payment/$asset.png',
              width: 40,
              height: 40,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
            title: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(subtitle),
            trailing: Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? AppColors.orange : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentStatus extends StatelessWidget {
  const _PaymentStatus({required this.confirmed, this.onViewOrder});

  final bool confirmed;
  final VoidCallback? onViewOrder;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.orangeSoft,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: confirmed
                  ? const Icon(
                      Icons.check_circle_outline,
                      size: 48,
                      color: AppColors.orange,
                    )
                  : Image.asset(
                      'assets/images/payment/ulima-mark.png',
                      width: 48,
                      height: 48,
                    ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            confirmed ? 'Pago confirmado' : 'Estamos procesando tu pago',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          Text(
            confirmed
                ? 'Tu pedido ya fue pagado.'
                : 'Esto puede tomar unos segundos.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 24),
          if (confirmed)
            FilledButton(
              onPressed: onViewOrder,
              child: const Text('Ver mi pedido'),
            )
          else
            const SizedBox(
              width: 220,
              child: LinearProgressIndicator(semanticsLabel: 'Procesando pago'),
            ),
        ],
      ),
    ),
  );
}
