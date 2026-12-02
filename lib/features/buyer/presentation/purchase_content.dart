import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/presentation/view_state.dart';
import '../domain/purchase.dart';
import 'purchase_view_model.dart';

class PurchaseContent extends StatelessWidget {
  const PurchaseContent({required this.viewModel, super.key});
  final PurchaseViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.busy) const LinearProgressIndicator(),
        if (vm.error case final error?)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ...switch (vm.screen) {
          BuyerScreen.cafeterias => _cafeterias(vm),
          BuyerScreen.catalog => _catalog(vm, vm.catalog!),
          BuyerScreen.product => _product(vm, vm.product!),
          BuyerScreen.cart => _cart(vm, vm.cart!),
          BuyerScreen.history => [
            const _Heading('Mis pedidos'),
            if (vm.history.isEmpty) const Text('Todavía no tienes pedidos.'),
            for (final order in vm.history)
              ListTile(
                title: Text(order.id),
                subtitle: Text(order.status),
                trailing: Text(_money(order.total)),
                onTap: vm.busy ? null : () => vm.showOrder(order.id),
              ),
          ],
          BuyerScreen.order => _order(context, vm, vm.order!),
        },
      ],
    );
  }

  List<Widget> _cafeterias(PurchaseViewModel vm) => [
    const _Heading('Cafeterías del campus'),
    if (vm.catalogState == ViewState.empty)
      const Text('No hay cafeterías disponibles.'),
    if (vm.catalogState == ViewState.error)
      OutlinedButton(
        onPressed: vm.busy ? null : vm.showCafeterias,
        child: const Text('Reintentar'),
      ),
    for (final cafeteria in vm.cafeterias)
      Card(
        child: ListTile(
          leading: const Icon(Icons.storefront_outlined),
          title: Text(cafeteria.name),
          subtitle: Text(
            '${cafeteria.building} · ${cafeteria.open ? 'Abierta' : 'Cerrada'}',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: vm.busy ? null : () => vm.showCatalog(cafeteria.id),
        ),
      ),
  ];

  List<Widget> _catalog(PurchaseViewModel vm, Catalog catalog) => [
    TextButton.icon(
      onPressed: vm.busy ? null : vm.showCafeterias,
      icon: const Icon(Icons.arrow_back),
      label: const Text('Cafeterías'),
    ),
    _Heading(catalog.cafeteria.name),
    if (catalog.products.isEmpty) const Text('El catálogo está vacío.'),
    for (final category in catalog.categories)
      if (catalog.products.any(
        (product) => product.categoryId == category.id,
      )) ...[
        _Heading(category.name),
        for (final product in catalog.products.where(
          (product) => product.categoryId == category.id,
        ))
          ListTile(
            title: Text(product.name),
            subtitle: product.sellable ? null : const Text('No disponible'),
            trailing: Text(_money(product.price)),
            onTap: vm.busy ? null : () => vm.showProduct(product.id),
          ),
      ],
  ];

  List<Widget> _product(PurchaseViewModel vm, Product product) => [
    TextButton.icon(
      onPressed: vm.busy ? null : vm.backToCatalog,
      icon: const Icon(Icons.arrow_back),
      label: const Text('Volver al catálogo'),
    ),
    _Heading(product.name),
    Text(product.description),
    Text(_money(product.price)),
    FilledButton(
      onPressed:
          vm.busy || !product.sellable || vm.catalog?.cafeteria.open != true
          ? null
          : vm.addProduct,
      child: Text(
        product.sellable && vm.catalog?.cafeteria.open == true
            ? 'Agregar al carrito'
            : 'No disponible',
      ),
    ),
  ];

  List<Widget> _cart(PurchaseViewModel vm, Cart cart) => [
    const _Heading('Tu carrito'),
    if (cart.items.isEmpty)
      const Text('Tu carrito está vacío.')
    else ...[
      for (final item in cart.items)
        ListTile(
          title: Text(item.name),
          subtitle: Text(item.sellable ? _money(item.total) : 'No disponible'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: item.quantity == 1 ? 'Quitar' : 'Reducir cantidad',
                onPressed: vm.busy
                    ? null
                    : () => item.quantity == 1
                          ? vm.remove(item.id)
                          : vm.changeQuantity(item.id, item.quantity - 1),
                icon: Icon(
                  item.quantity == 1 ? Icons.delete_outline : Icons.remove,
                ),
              ),
              Text('${item.quantity}'),
              IconButton(
                tooltip: 'Aumentar cantidad',
                onPressed: vm.busy || !item.sellable || item.quantity >= 20
                    ? null
                    : () => vm.changeQuantity(item.id, item.quantity + 1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
      Text('Total sin entrega · ${_money(cart.total)}'),
      const SizedBox(height: 12),
      SegmentedButton<Fulfillment>(
        segments: const [
          ButtonSegment(value: Fulfillment.delivery, label: Text('Delivery')),
          ButtonSegment(value: Fulfillment.pickup, label: Text('Recojo')),
        ],
        selected: {vm.mode},
        onSelectionChanged: vm.busy
            ? null
            : (values) => vm.selectMode(values.single),
      ),
      if (vm.mode == Fulfillment.delivery) ...[
        const SizedBox(height: 12),
        DropdownButton<DeliveryPoint>(
          isExpanded: true,
          value: vm.points.where((point) => point.id == vm.pointId).firstOrNull,
          hint: const Text('Selecciona un punto de entrega'),
          items: [
            for (final point in vm.points)
              DropdownMenuItem(value: point, child: Text(point.label)),
          ],
          onChanged: vm.busy ? null : (point) => vm.selectPoint(point?.id),
        ),
      ],
      FilledButton(
        onPressed:
            vm.busy ||
                cart.items.any((item) => !item.sellable) ||
                (vm.mode == Fulfillment.delivery && vm.pointId == null)
            ? null
            : vm.checkout,
        child: const Text('Crear pedido'),
      ),
    ],
  ];

  List<Widget> _order(
    BuildContext context,
    PurchaseViewModel vm,
    Order order,
  ) => [
    const _Heading('Detalle del pedido'),
    SelectableText(order.id),
    Text(order.status, key: const Key('buyerOrderStatus')),
    Text('Total · ${_money(order.total)}'),
    if (order.status == 'PENDIENTE_PAGO' && kDebugMode) ...[
      FilledButton(
        onPressed: vm.busy ? null : vm.pay,
        child: const Text('Pagar (prueba)'),
      ),
      TextButton(
        onPressed: vm.busy ? null : () => vm.pay(decline: true),
        child: const Text('Simular pago rechazado'),
      ),
    ],
    if (vm.buyerOtp case final otp?)
      Card(
        child: ListTile(
          title: const Text('Código de entrega'),
          subtitle: SelectableText(otp, key: const Key('buyerOtp')),
        ),
      ),
    if (vm.tracking case final tracking?) ...[
      const _Heading('Seguimiento de la entrega'),
      for (final event in tracking.events)
        ListTile(
          leading: const Icon(Icons.check_circle_outline),
          title: Text(event.label),
          subtitle: Text(
            MaterialLocalizations.of(context).formatTimeOfDay(
              TimeOfDay.fromDateTime(event.occurredAt.toLocal()),
            ),
          ),
        ),
    ] else if (order.status == 'LISTO_PARA_REPARTO' && order.deliveryId == null)
      OutlinedButton(
        onPressed: vm.busy ? null : () => _linkDelivery(context, vm),
        child: const Text('Vincular seguimiento por ID'),
      ),
    OutlinedButton(
      onPressed: vm.busy ? null : vm.refreshOrder,
      child: const Text('Actualizar pedido'),
    ),
  ];

  Future<void> _linkDelivery(BuildContext context, PurchaseViewModel vm) async {
    var input = '';
    final id = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ID de la entrega'),
        content: TextField(onChanged: (value) => input = value),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, input),
            child: const Text('Vincular'),
          ),
        ],
      ),
    );
    if (id != null && context.mounted) await vm.linkTracking(id);
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(label, style: Theme.of(context).textTheme.titleLarge),
  );
}

String _money(int cents) => 'S/ ${(cents / 100).toStringAsFixed(2)}';
