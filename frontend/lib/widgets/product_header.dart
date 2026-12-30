import 'package:flutter/material.dart';

import '../models/product.dart';

/// Small picture beside the product names, so the price history fits below.
class ProductHeader extends StatelessWidget {
  final Product product;

  const ProductHeader({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url = product.offImageUrl;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          key: const ValueKey('product-picture'),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 56,
            height: 56,
            color: theme.colorScheme.surfaceContainerHighest,
            child: url == null
                ? const Icon(Icons.shopping_bag_outlined)
                : Image.network(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported),
                  ),
          ),
        ),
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
