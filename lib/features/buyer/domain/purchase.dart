typedef Cafeteria = ({String id, String name, String building, bool open});
typedef Category = ({String id, String name});
typedef Product = ({
  String id,
  String name,
  String categoryId,
  String description,
  String? imageUrl,
  int price,
  bool sellable,
});
typedef Catalog = ({
  Cafeteria cafeteria,
  List<Category> categories,
  List<Product> products,
});
typedef CartItem = ({
  String id,
  String productId,
  String name,
  int quantity,
  int total,
  bool sellable,
});
typedef Cart = ({String? cafeteriaId, List<CartItem> items, int total});
typedef DeliveryPoint = ({String id, String label});
typedef Order = ({
  String id,
  String buyerId,
  String status,
  int total,
  String? deliveryCode,
  String? deliveryId,
});

enum Fulfillment {
  pickup('PICK-UP'),
  delivery('DELIVERY');

  const Fulfillment(this.apiValue);
  final String apiValue;
}
