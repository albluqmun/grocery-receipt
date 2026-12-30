import 'package:flutter/material.dart';

import '../models/price_history_entry.dart';
import '../utils/formatters.dart';
import '../utils/price_evolution.dart';
import 'price_change.dart';
import 'price_chart.dart';
import 'purchase_list.dart';

/// Latest price, its evolution and the purchases behind it.
class PriceHistorySection extends StatefulWidget {
  /// Newest first, as the API returns them.
  final List<PriceHistoryEntry> entries;

  const PriceHistorySection({super.key, required this.entries});

  @override
  State<PriceHistorySection> createState() => _PriceHistorySectionState();
}

class _PriceHistorySectionState extends State<PriceHistorySection> {
  PricePeriod _period = PricePeriod.all;

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text('Sin histórico de compras.'),
      );
    }

    final evolution = buildPriceEvolution(entries, _period);
    final priceStyle =
        Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700);
    // A chart needs two different dates.
    final hasChart = entries.first.date != entries.last.date;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatPrice(evolution.latest.price), style: priceStyle),
                if (entries.length == 1)
                  const Text('Solo una compra. La gráfica aparecerá con la segunda.')
                else if (!hasChart)
                  const Text('La gráfica aparecerá cuando lo compres otro día.')
                else ...[
                  _summary(evolution),
                  if (hasMoreThanAYear(entries)) ...[
                    const SizedBox(height: 12),
                    SegmentedButton<PricePeriod>(
                      segments: const [
                        ButtonSegment(value: PricePeriod.year, label: Text('1 año')),
                        ButtonSegment(value: PricePeriod.all, label: Text('Todo')),
                      ],
                      selected: {_period},
                      showSelectedIcon: false,
                      onSelectionChanged: (selection) =>
                          setState(() => _period = selection.single),
                    ),
                  ],
                  const SizedBox(height: 16),
                  // A new chart per period: fl_chart keeps the touched spots and would draw
                  // them against the new data.
                  PriceChart(key: ValueKey(_period), evolution: evolution),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        PurchaseList(evolution: evolution),
      ],
    );
  }

  Widget _summary(PriceEvolution evolution) {
    final since = formatMonth(evolution.start);
    if (evolution.difference != 0) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PriceChange(difference: evolution.difference, suffix: ' (${evolution.percentage} %)'),
          Text('desde $since'),
        ],
      );
    }
    return Text(evolution.neverChanged ? 'Sin cambios desde $since' : 'Igual que en $since');
  }
}
