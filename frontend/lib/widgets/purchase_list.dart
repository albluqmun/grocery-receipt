import 'package:flutter/material.dart';

import '../models/price_history_entry.dart';
import '../utils/formatters.dart';
import '../utils/price_evolution.dart';
import 'price_change.dart';

/// Every purchase of the period, newest first.
class PurchaseList extends StatelessWidget {
  final PriceEvolution evolution;

  const PurchaseList({super.key, required this.evolution});

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Compras', style: titleStyle)),
            Text('${evolution.purchaseCount}', style: titleStyle),
          ],
        ),
        const SizedBox(height: 4),
        for (final point in evolution.points.reversed)
          for (final entry in point.entries) ...[
            const Divider(height: 1),
            _PurchaseRow(entry: entry, previousPrice: point.previousPrice),
          ],
      ],
    );
  }
}

class _PurchaseRow extends StatelessWidget {
  final PriceHistoryEntry entry;
  final double? previousPrice;

  const _PurchaseRow({required this.entry, required this.previousPrice});

  @override
  Widget build(BuildContext context) {
    final previous = previousPrice;
    final difference = previous == null ? 0.0 : priceDifference(previous, entry.unitPrice);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatDate(entry.date)),
                Text(storeLabel(entry.supermarketName, entry.supermarketLocality),
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatPrice(entry.unitPrice)),
              if (difference != 0) PriceChange(difference: difference),
            ],
          ),
        ],
      ),
    );
  }
}
