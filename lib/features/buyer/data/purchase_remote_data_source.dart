import '../../../core/network/api_client.dart';
import '../domain/purchase.dart';

typedef Json = Map<String, dynamic>;

class PurchaseRemoteDataSource {
  const PurchaseRemoteDataSource(this._api);
  final ApiClient _api;
  static const _prefix = '/api/v1';

  Future<Json> cafeterias() => _api.get('$_prefix/cafeterias');
  Future<Json> cafeteria(String id) =>
      _api.get('$_prefix/cafeterias/${Uri.encodeComponent(id)}');
  Future<Json> categories(String id) =>
      _api.get('$_prefix/cafeterias/${Uri.encodeComponent(id)}/categories');
  Future<Json> products(String id) =>
      _api.get('$_prefix/cafeterias/${Uri.encodeComponent(id)}/products');
  Future<Json> product(String id) =>
      _api.get('$_prefix/products/${Uri.encodeComponent(id)}');
  Future<Json> cart() => _api.get('$_prefix/cart');
  Future<Json> add(String productId) => _api.post(
    '$_prefix/cart/items',
    body: {'productId': productId, 'quantity': 1},
  );
  Future<Json> changeQuantity(String id, int quantity) => _api.patch(
    '$_prefix/cart/items/${Uri.encodeComponent(id)}',
    body: {'quantity': quantity},
  );
  Future<Json> remove(String id) =>
      _api.delete('$_prefix/cart/items/${Uri.encodeComponent(id)}');
  Future<Json> points() => _api.get('$_prefix/delivery-points');
  Future<Json> checkout(Fulfillment mode, String? pointId, String key) =>
      _api.post(
        '$_prefix/orders/checkout',
        headers: {'Idempotency-Key': key},
        body: {
          'deliveryMode': mode.apiValue,
          if (mode == Fulfillment.delivery) 'dropoffPointId': pointId,
        },
      );
  Future<Json> pay(String id, String token) => _api.post(
    '$_prefix/orders/${Uri.encodeComponent(id)}/payments',
    body: {'paymentToken': token},
  );
  Future<Json> order(String id) =>
      _api.get('$_prefix/orders/${Uri.encodeComponent(id)}');
  Future<Json> history() => _api.get('$_prefix/orders/me/history');
}
