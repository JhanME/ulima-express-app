import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/presentation/view_state.dart';
import '../../delivery/domain/models/delivery_models.dart';
import '../../delivery/domain/repositories/delivery_repository.dart';
import '../domain/purchase.dart';
import '../domain/purchase_repository.dart';

enum BuyerScreen { cafeterias, catalog, product, cart, history, order }

enum DemoPaymentMethod { yape, plin, card }

enum PaymentStep { method, processing, confirmed }

class PurchaseViewModel extends ChangeNotifier {
  PurchaseViewModel(
    this._repository,
    this._deliveries, {
    required this.buyerId,
    required this.onUnauthorized,
  });

  final PurchaseRepository _repository;
  final DeliveryRepository _deliveries;
  final String buyerId;
  final Future<void> Function() onUnauthorized;
  BuyerScreen screen = BuyerScreen.cafeterias;
  ViewState catalogState = ViewState.initial;
  bool busy = false;
  bool _disposed = false;
  String? error;
  List<Cafeteria> cafeterias = [];
  Catalog? catalog;
  Product? product;
  Cart? cart;
  List<DeliveryPoint> points = [];
  List<Order> history = [];
  Order? order;
  DeliveryTracking? tracking;

  /// The last tracking read hit a failover; the last tracking stays visible.
  bool trackingReconnecting = false;
  Fulfillment mode = Fulfillment.delivery;
  String? pointId;
  final Map<(Fulfillment, String?), String> _checkoutKeys = {};
  final Map<String, String> _linkedDeliveries = {};
  Timer? _poll;
  PaymentStep? paymentStep;
  DemoPaymentMethod paymentMethod = DemoPaymentMethod.yape;

  String? get buyerOtp =>
      order?.buyerId == buyerId ? order?.deliveryCode : null;

  Future<void> showCafeterias() => _run(() async {
    screen = BuyerScreen.cafeterias;
    catalogState = ViewState.loading;
    try {
      cafeterias = await _repository.cafeterias();
      catalogState = cafeterias.isEmpty ? ViewState.empty : ViewState.success;
    } catch (_) {
      catalogState = ViewState.error;
      rethrow;
    }
  });

  Future<void> showCatalog(String id) => _run(() async {
    final result = await _repository.catalog(id);
    catalog = result;
    screen = BuyerScreen.catalog;
  });

  Future<void> showProduct(String id) => _run(() async {
    product = await _repository.product(id);
    screen = BuyerScreen.product;
  });

  void backToCatalog() {
    if (busy) return;
    screen = BuyerScreen.catalog;
    error = null;
    notifyListeners();
  }

  Future<void> addProduct() => _run(() async {
    final item = product;
    if (item == null || !item.sellable || catalog?.cafeteria.open != true) {
      return;
    }
    cart = await _repository.add(item.id);
    _checkoutKeys.clear();
    screen = BuyerScreen.cart;
    points = await _repository.points();
    if (!points.any((point) => point.id == pointId)) pointId = null;
  });

  Future<void> showCart() => _run(() async {
    cart = await _repository.cart();
    screen = BuyerScreen.cart;
    points = await _repository.points();
    if (!points.any((point) => point.id == pointId)) pointId = null;
  });

  Future<void> changeQuantity(String id, int quantity) => _run(() async {
    cart = await _repository.changeQuantity(id, quantity);
    _checkoutKeys.clear();
  });

  Future<void> remove(String id) => _run(() async {
    cart = await _repository.remove(id);
    _checkoutKeys.clear();
  });

  void selectMode(Fulfillment value) {
    if (busy) return;
    mode = value;
    notifyListeners();
  }

  void selectPoint(String? value) {
    if (busy) return;
    pointId = value;
    notifyListeners();
  }

  Future<void> checkout() => _run(() async {
    final selectedPoint = mode == Fulfillment.delivery ? pointId : null;
    if (mode == Fulfillment.delivery &&
        !points.any((point) => point.id == selectedPoint)) {
      throw const ApiException(
        message: 'Elige un punto de entrega autorizado.',
      );
    }
    final key = _checkoutKeys.putIfAbsent((mode, selectedPoint), () {
      return 'checkout-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
    });
    order = await _repository.checkout(mode, selectedPoint, key);
    _checkoutKeys.clear();
    cart = null;
    tracking = null;
    screen = BuyerScreen.order;
  });

  void openPayment() {
    if (!kDebugMode || busy || order?.status != 'PENDIENTE_PAGO') return;
    error = null;
    paymentMethod = DemoPaymentMethod.yape;
    paymentStep = PaymentStep.method;
    notifyListeners();
  }

  void selectPaymentMethod(DemoPaymentMethod method) {
    if (busy || paymentStep != PaymentStep.method) return;
    paymentMethod = method;
    notifyListeners();
  }

  void closePayment() {
    if (paymentStep == PaymentStep.processing) return;
    paymentStep = null;
    notifyListeners();
  }

  Future<void> submitPayment({bool decline = false}) => _run(() async {
    if (!kDebugMode ||
        paymentStep != PaymentStep.method ||
        order?.status != 'PENDIENTE_PAGO') {
      return;
    }
    paymentStep = PaymentStep.processing;
    try {
      await Future.wait<void>([
        _pay(decline: decline),
        Future<void>.delayed(const Duration(milliseconds: 850)),
      ]);
    } finally {
      paymentStep = switch (order?.status) {
        'PAGADO' ||
        'EN_PREPARACION' ||
        'LISTO_PARA_RECOJO' ||
        'LISTO_PARA_REPARTO' ||
        'COMPLETADO' => PaymentStep.confirmed,
        _ => PaymentStep.method,
      };
    }
  });

  Future<void> pay({bool decline = false}) =>
      _run(() => _pay(decline: decline));

  Future<void> _pay({required bool decline}) async {
    final current = order;
    if (!kDebugMode || current == null || current.status != 'PENDIENTE_PAGO') {
      return;
    }
    order = await _repository.pay(
      current.id,
      decline ? 'tok_declined' : 'tok_visa',
    );
    await _refreshOrder(current.id);
  }

  Future<void> showHistory() => _run(() async {
    history = await _repository.history();
    screen = BuyerScreen.history;
  });

  Future<void> showOrder(String id) => _run(() async {
    final detail = await _repository.order(id);
    order = detail;
    tracking = null;
    screen = BuyerScreen.order;
    await _loadTracking(detail);
  });

  Future<void> refreshOrder({bool background = false}) => _run(() async {
    final current = order;
    if (screen == BuyerScreen.order && current != null) {
      await _refreshOrder(current.id);
    }
  }, background: background);

  Future<void> _refreshOrder(String id) async {
    final detail = await _repository.order(id);
    order = detail;
    await _loadTracking(detail);
  }

  Future<void> linkTracking(String deliveryId) => _run(() async {
    final current = order;
    if (current == null || deliveryId.trim().isEmpty) return;
    final delivery = await _deliveries.getDelivery(deliveryId.trim());
    if (delivery.orderId != current.id) {
      throw const ApiException(
        message: 'La entrega no corresponde a este pedido.',
      );
    }
    _linkedDeliveries[current.id] = delivery.id;
    await _loadTracking(current);
  });

  Future<void> _loadTracking(Order detail) async {
    final id = detail.deliveryId ?? _linkedDeliveries[detail.id];
    if (id != null && id.isNotEmpty) {
      try {
        tracking = await _deliveries.getTracking(id);
        trackingReconnecting = false;
      } on ApiException catch (failure) {
        if (!failure.isTransient) rethrow;
        // Keep the last tracking while the delivery service fails over.
        trackingReconnecting = true;
      }
    }
  }

  void startPolling() {
    if (_disposed || _poll != null) return;
    _poll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (screen == BuyerScreen.order && paymentStep == null) {
        unawaited(refreshOrder(background: true));
      }
    });
  }

  void stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool background = false,
  }) async {
    if (_disposed || busy) return;
    busy = true;
    if (!background) error = null;
    final operation = _actionSafely(action, background: background);
    if (!background) notifyListeners();
    await operation;
    busy = false;
    if (!_disposed) notifyListeners();
  }

  Future<void> _actionSafely(
    Future<void> Function() action, {
    required bool background,
  }) async {
    try {
      await action();
    } on ApiException catch (failure) {
      if (_disposed) return;
      if (background && failure.isTransient) {
        // A periodic refresh during a failover: keep what is on screen.
        trackingReconnecting = true;
      } else if (failure.statusCode == 401) {
        await onUnauthorized();
      } else {
        error = switch (failure.code) {
          'CART_DIFFERENT_CAFETERIA' => 'Tu carrito ya tiene productos de otra cafetería. Retíralos antes de continuar.',
          'PAYMENT_DECLINED' => 'Pago rechazado. Puedes intentar de nuevo.',
          _ => failure.message,
        };
      }
    } on Object {
      if (!_disposed) {
        error = 'No pudimos completar la operación. Intenta nuevamente.';
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    stopPolling();
    super.dispose();
  }
}
