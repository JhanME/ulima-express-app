import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class CatalogPhoto extends StatelessWidget {
  const CatalogPhoto.cafeteria(String id, {super.key})
    : _asset = id == 'caf-norte' ? 'cafeteria-norte' : 'cafeteria-central',
      _url = null,
      _icon = Icons.storefront_outlined,
      unavailable = false;

  CatalogPhoto.product(
    String id, {
    String name = '',
    String? imageUrl,
    this.unavailable = false,
    super.key,
  }) : _asset = _productAsset(id, name),
       _url = imageUrl,
       _icon = Icons.restaurant_outlined;

  final String? _asset;
  final String? _url;
  final IconData _icon;
  final bool unavailable;

  static String? _productAsset(String id, String name) {
    final local = switch (id) {
      'prd-cafe-americano' => 'americano',
      'prd-jugo-naranja' => 'orange',
      'prd-triple' => 'sandwich',
      'prd-empanada-agotada' => 'empanada',
      'prd-alfajor' => 'alfajor',
      _ => null,
    };
    if (local != null) return local;
    final label = name.toLowerCase();
    if (label.contains('latte')) return 'coffee';
    if (label.contains('bowl')) return 'bowl';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.orangeSoft,
      child: Center(child: Icon(_icon, color: AppColors.orange)),
    );
    final asset = _asset;
    final local = asset == null
        ? placeholder
        : Image.asset(
            'assets/images/catalog/$asset.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => placeholder,
          );
    final uri = Uri.tryParse(_url ?? '');
    final photo = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? Image.network(
            uri.toString(),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => local,
          )
        : local;
    return SizedBox.expand(
      child: unavailable
          ? ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Colors.grey,
                BlendMode.saturation,
              ),
              child: photo,
            )
          : photo,
    );
  }
}
