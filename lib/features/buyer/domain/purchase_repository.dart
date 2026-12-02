import 'purchase.dart';

abstract interface class PurchaseRepository {
  Future<List<Cafeteria>> cafeterias();
  Future<Catalog> catalog(String cafeteriaId);
  Future<Product> product(String id);
  Future<Cart> cart();
  Future<Cart> add(String productId);
  Future<Cart> changeQuantity(String itemId, int quantity);
  Future<Cart> remove(String itemId);
  Future<List<DeliveryPoint>> points();
  Future<Order> checkout(Fulfillment mode, String? pointId, String key);
  Future<Order> pay(String id, String token);
  Future<Order> order(String id);
  Future<List<Order>> history();
}
