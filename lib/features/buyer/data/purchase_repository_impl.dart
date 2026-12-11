import '../domain/purchase.dart';
import '../domain/purchase_repository.dart';
import 'purchase_remote_data_source.dart';

class PurchaseRepositoryImpl implements PurchaseRepository {
  const PurchaseRepositoryImpl(this._remote);
  final PurchaseRemoteDataSource _remote;

  @override
  Future<List<Cafeteria>> cafeterias() async =>
      _list((await _remote.cafeterias())['items']).map(_cafeteria).toList();

  @override
  Future<Catalog> catalog(String cafeteriaId) async {
    final data = await Future.wait([
      _remote.cafeteria(cafeteriaId),
      _remote.categories(cafeteriaId),
      _remote.products(cafeteriaId),
    ]);
    return (
      cafeteria: _cafeteria(data[0]),
      categories: _list(data[1]['items'])
          .map(
            (json) => (id: json['id'] as String, name: json['name'] as String),
          )
          .toList(),
      products: _list(data[2]['categories'])
          .expand((group) => _list(group['products']))
          .map(_product)
          .toList(),
    );
  }

  @override
  Future<Product> product(String id) async =>
      _product(await _remote.product(id));
  @override
  Future<Cart> cart() async => _cart(await _remote.cart());
  @override
  Future<Cart> add(String productId) async =>
      _cart(await _remote.add(productId));
  @override
  Future<Cart> changeQuantity(String itemId, int quantity) async =>
      _cart(await _remote.changeQuantity(itemId, quantity));
  @override
  Future<Cart> remove(String itemId) async =>
      _cart(await _remote.remove(itemId));
  @override
  Future<List<DeliveryPoint>> points() async =>
      _list((await _remote.points())['items'])
          .map(
            (json) =>
                (id: json['id'] as String, label: json['label'] as String),
          )
          .toList();
  @override
  Future<Order> checkout(Fulfillment mode, String? pointId, String key) async =>
      _order(await _remote.checkout(mode, pointId, key));
  @override
  Future<Order> pay(String id, String token) async =>
      _order(await _remote.pay(id, token));
  @override
  Future<Order> order(String id) async =>
      _order(await _remote.order(id), includeCode: true);
  @override
  Future<List<Order>> history() async =>
      _list((await _remote.history())['items']).map(_order).toList();
}

Iterable<Json> _list(Object? value) => (value as List).cast<Json>();
int _cents(Object? value) => (value as Json)['amountCents'] as int;
int _total(Json json) => _cents((json['breakdown'] as Json)['total']);

Cafeteria _cafeteria(Json json) => (
  id: json['id'] as String,
  name: json['name'] as String,
  building: (json['location'] as Json)['building'] as String,
  open: json['isOpenNow'] as bool,
);

Product _product(Json json) => (
  id: json['id'] as String,
  name: json['name'] as String,
  categoryId: json['categoryId'] as String,
  description: json['description'] as String,
  imageUrl: json['imageUrl'] as String?,
  price: _cents(json['price']),
  sellable: json['sellable'] as bool? ?? json['availability'] == 'DISPONIBLE',
);

Cart _cart(Json json) => (
  cafeteriaId: json['cafeteriaId'] as String?,
  items: _list(json['items'])
      .map(
        (item) => (
          id: item['id'] as String,
          productId: item['productId'] as String,
          name: item['name'] as String,
          quantity: item['quantity'] as int,
          total: _cents(item['lineTotal']),
          sellable: item['sellable'] as bool,
        ),
      )
      .toList(),
  total: _total(json),
);

Order _order(Json json, {bool includeCode = false}) => (
  id: json['id'] as String,
  buyerId: json['buyerId'] as String,
  status: json['status'] as String,
  total: _total(json),
  deliveryCode: includeCode ? json['deliveryCode'] as String? : null,
  deliveryId: json['deliveryId'] as String?,
);
