import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/presentation/short_id.dart';
import '../../../core/presentation/view_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../delivery/presentation/service_instance_badge.dart';
import '../domain/purchase.dart';
import 'catalog_photo.dart';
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
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: const Icon(
                    Icons.receipt_long_outlined,
                    color: AppColors.orange,
                  ),
                  title: Text(
                    'Pedido ${shortId(order.id)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(orderStatusLabel(order.status)),
                  trailing: Text(
                    _money(order.total),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: vm.busy ? null : () => vm.showOrder(order.id),
                ),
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
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          onTap: vm.busy ? null : () => vm.showCatalog(cafeteria.id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 2.3,
                child: CatalogPhoto.cafeteria(cafeteria.id),
              ),
              ListTile(
                title: Text(
                  cafeteria.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${cafeteria.building} · ${cafeteria.open ? 'Abierta' : 'Cerrada'}',
                ),
                trailing: const Icon(Icons.chevron_right),
              ),
            ],
          ),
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
          Card(
            clipBehavior: Clip.antiAlias,
            margin: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: vm.busy ? null : () => vm.showProduct(product.id),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    _PhotoThumbnail(child: _productPhoto(product)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            product.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            product.sellable
                                ? _money(product.price)
                                : 'No disponible',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
      ],
  ];

  List<Widget> _product(PurchaseViewModel vm, Product product) => [
    TextButton.icon(
      onPressed: vm.busy ? null : vm.backToCatalog,
      icon: const Icon(Icons.arrow_back),
      label: const Text('Volver al catálogo'),
    ),
    ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(aspectRatio: 1.65, child: _productPhoto(product)),
    ),
    const SizedBox(height: 6),
    _Heading(product.name),
    Text(product.description, style: const TextStyle(color: AppColors.muted)),
    const SizedBox(height: 8),
    Text(
      _money(product.price),
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    ),
    const SizedBox(height: 16),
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
          contentPadding: EdgeInsets.zero,
          leading: _PhotoThumbnail(
            size: 48,
            child: CatalogPhoto.product(
              item.productId,
              name: item.name,
              unavailable: !item.sellable,
            ),
          ),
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
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Pedido ${shortId(order.id)}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          _OrderStatusChip(order.status),
        ],
      ),
    ),
    Text(
      'Total · ${_money(order.total)}',
      style: const TextStyle(color: AppColors.muted),
    ),
    const SizedBox(height: 8),
    if (order.status == 'PENDIENTE_PAGO' && kDebugMode)
      FilledButton(
        onPressed: vm.busy ? null : vm.openPayment,
        child: const Text('Continuar al pago'),
      ),
    if (vm.buyerOtp case final otp?)
      Card(
        child: ListTile(
          title: const Text('Código de entrega'),
          subtitle: SelectableText(otp, key: const Key('buyerOtp')),
        ),
      ),
    if (vm.tracking case final tracking?) ...[
      const _Heading('Seguimiento de la entrega'),
      ServiceInstanceBadge(
        instance: tracking.serviceInstance,
        reconnecting: vm.trackingReconnecting,
      ),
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

CatalogPhoto _productPhoto(Product product) => CatalogPhoto.product(
  product.id,
  name: product.name,
  imageUrl: product.imageUrl,
  unavailable: !product.sellable,
);

class _PhotoThumbnail extends StatelessWidget {
  const _PhotoThumbnail({required this.child, this.size = 76});

  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
  );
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

/// Readable label for the order status codes the backend sends.
String orderStatusLabel(String status) => switch (status) {
  'PENDIENTE_PAGO' => 'Pendiente de pago',
  'PAGADO' => 'Pagado',
  'EN_PREPARACION' => 'En preparación',
  'LISTO_PARA_RECOJO' => 'Listo para recoger',
  'LISTO_PARA_REPARTO' => 'Listo para reparto',
  'COMPLETADO' => 'Completado',
  'CANCELADO' => 'Cancelado',
  _ => status.replaceAll('_', ' '),
};

class _OrderStatusChip extends StatelessWidget {
  const _OrderStatusChip(this.status);
  final String status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.orangeSoft,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      orderStatusLabel(status),
      key: const Key('buyerOrderStatus'),
      style: const TextStyle(
        color: AppColors.orangeDark,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    ),
  );
}

String _money(int cents) => 'S/ ${(cents / 100).toStringAsFixed(2)}';
