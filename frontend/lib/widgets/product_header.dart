import 'package:flutter/material.dart';

import '../models/product.dart';
import 'product_picture.dart';

/// Small picture beside the product names, so the price history fits below.
class ProductHeader extends StatelessWidget {
  final Product product;

  const ProductHeader({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProductPicture(url: product.offImageUrl),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(product.name, style: theme.textTheme.headlineSmall),
              if (product.displayBrand != null) Text(product.displayBrand!),
              if (product.displayOffName != null)
                Text(product.displayOffName!, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
