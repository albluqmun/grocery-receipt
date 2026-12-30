import 'package:flutter/material.dart';

import '../models/product.dart';
import 'link_row.dart';

class ProductTile extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const ProductTile({super.key, required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final url = product.offImageUrl;
    final displayBrand = product.displayBrand;
    final displayOffName = product.displayOffName;
    return LinkRow(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 40,
          height: 40,
          color: Theme.of(context).scaffoldBackgroundColor,
          child: url == null
              ? const Icon(Icons.shopping_bag_outlined)
              : Image.network(
                  url,
                  fit: BoxFit.cover,
                  webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                  errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported),
                ),
        ),
      ),
      title: product.name,
      subtitle: [
        if (displayBrand != null) displayBrand,
        if (displayOffName != null) displayOffName,
      ].join(' · '),
      onTap: onTap,
    );
  }
}
