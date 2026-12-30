import 'package:flutter/material.dart';

import 'product_image.dart';

/// Small product picture that shows across the screen on tap.
class ProductPicture extends StatelessWidget {
  final String? url;

  const ProductPicture({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final box = ProductThumbnail(
      key: const ValueKey('product-picture'),
      url: url,
      size: 56,
      fit: BoxFit.contain,
    );
    if (url == null) return box;

    return Semantics(
      container: true,
      button: true,
      label: 'Ampliar imagen',
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          barrierColor: Colors.black87,
          builder: (_) => _LargePicture(url: url),
        ),
        child: box,
      ),
    );
  }
}

/// The whole picture on the dialog barrier. A tap anywhere closes it.
class _LargePicture extends StatelessWidget {
  final String url;

  const _LargePicture({required this.url});

  @override
  Widget build(BuildContext context) {
    void close() => Navigator.of(context).pop();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: close,
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  // The stored pictures are 400 px: larger than this they look blurry.
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600, maxHeight: 600),
                    child: AspectRatio(
                      key: const ValueKey('large-picture'),
                      aspectRatio: 1,
                      child: ProductImage(url: url, fit: BoxFit.contain, errorColor: Colors.white),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  icon: const Icon(Icons.close),
                  color: Colors.white,
                  tooltip: 'Cerrar',
                  onPressed: close,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
