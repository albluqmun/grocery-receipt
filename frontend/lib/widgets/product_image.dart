import 'package:flutter/material.dart';

/// A product picture from any site. One set by hand can be on a site without CORS,
/// and then the browser draws it.
class ProductImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final Color? errorColor;

  const ProductImage({super.key, required this.url, required this.fit, this.errorColor});

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      fit: fit,
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      errorBuilder: (_, __, ___) => Icon(Icons.image_not_supported, color: errorColor),
    );
  }
}

/// Small square picture of a product, or a placeholder without one.
class ProductThumbnail extends StatelessWidget {
  final String? url;
  final double size;
  final BoxFit fit;

  const ProductThumbnail({super.key, required this.url, required this.size, required this.fit});

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: size,
        height: size,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: url == null
            ? const Icon(Icons.shopping_bag_outlined)
            : ProductImage(url: url, fit: fit),
      ),
    );
  }
}
