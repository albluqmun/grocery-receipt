import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/price_history_entry.dart';
import '../utils/formatters.dart';
import '../utils/price_evolution.dart';
import 'link_row.dart';
import 'price_change.dart';
import 'row_card.dart';

/// Every purchase of the period, newest first. Each one opens its receipt.
class PurchaseList extends StatelessWidget {
  final PriceEvolution evolution;

  const PurchaseList({super.key, required this.evolution});

  @override
  Widget build(BuildContext context) {
    return RowCard(
      title: 'Compras',
      count: evolution.purchaseCount,
      rows: [
        for (final point in evolution.points.reversed)
          for (final entry in point.entries)
            _PurchaseRow(entry: entry, previousPrice: point.previousPrice),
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
    return LinkRow(
      title: formatDate(entry.date),
      subtitle: storeLabel(entry.supermarketName, entry.supermarketLocality),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(formatPrice(entry.unitPrice)),
          if (difference != 0) PriceChange(difference: difference),
        ],
      ),
      onTap: () => context.push('/ticket/${entry.ticketId}'),
    );
  }
}
