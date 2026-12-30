import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/price_history.dart';
import '../providers/product_detail.dart';
import '../utils/error_messages.dart';
import '../widgets/price_history_section.dart';
import '../widgets/product_header.dart';

class ProductScreen extends ConsumerWidget {
  final String productId;
  const ProductScreen({super.key, required this.productId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = ref.watch(productDetailProvider(productId));
    final history = ref.watch(priceHistoryProvider(productId));

    return Scaffold(
      appBar: AppBar(title: const Text('Producto')),
      body: product.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyErrorMessage(e))),
        data: (p) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ProductHeader(product: p),
                  const SizedBox(height: 24),
                  history.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => Text(friendlyErrorMessage(e)),
                    data: (entries) => PriceHistorySection(entries: entries),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
