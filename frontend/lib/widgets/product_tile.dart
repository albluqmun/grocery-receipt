import 'package:flutter/material.dart';

import '../models/product.dart';
import 'link_row.dart';
import 'product_image.dart';

class ProductTile extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const ProductTile({super.key, required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final displayBrand = product.displayBrand;
    final displayOffName = product.displayOffName;
    return LinkRow(
      leading: ProductThumbnail(url: product.offImageUrl, size: 40, fit: BoxFit.cover),
      title: product.name,
      subtitle: [
        if (displayBrand != null) displayBrand,
        if (displayOffName != null) displayOffName,
      ].join(' · '),
      onTap: onTap,
    );
  }
}
