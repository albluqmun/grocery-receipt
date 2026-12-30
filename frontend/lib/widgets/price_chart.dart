import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../utils/formatters.dart';
import '../utils/price_evolution.dart';

const _height = 190.0;
// .02 is for one cent changes: with .05 both labels would land on the excluded edges.
const _axisSteps = [.02, .05, .1, .2, .25, .5, 1.0, 2.0, 5.0, 10.0, 20.0, 50.0];

/// Step line of the price over time. The period must be longer than zero days.
class PriceChart extends StatelessWidget {
  final PriceEvolution evolution;

  const PriceChart({super.key, required this.evolution});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final labelStyle = Theme.of(context).textTheme.bodySmall;
    final start = evolution.start;
    final points = evolution.points;
    // The x axis counts days from the start of the period.
    double daysFromStart(DateTime date) => (dayNumber(date) - dayNumber(start)).toDouble();
    final pointsByDay = {for (final p in points) daysFromStart(p.date): p};
    final span = daysFromStart(evolution.latest.date);

    DateTime dateAt(double day) => DateTime(start.year, start.month, start.day + day.round());
    // Start, middle and end. Days instead of months when a month would repeat.
    final axisMonths = {for (final day in [0.0, span / 2, span]) formatShortMonth(dateAt(day))};
    final formatAxisDate = axisMonths.length < 3 ? formatDayMonth : formatShortMonth;

    final prices = [evolution.startPrice, for (final p in points) p.price];
    final lowest = prices.reduce(min);
    final highest = prices.reduce(max);
    final flat = lowest == highest;
    final margin =
        flat ? max(lowest * 0.1, 0.01) : max((highest - lowest) * 0.12, 0.02);
    final minY = lowest - margin;
    final maxY = highest + margin;
    // A flat price gets one label, at the price itself.
    final step = flat
        ? margin * 2
        : _axisSteps.firstWhere(
            (s) => (maxY - minY) / s <= 4,
            orElse: () => (maxY - minY) / 4,
          );

    final bar = LineChartBarData(
      spots: [for (final MapEntry(:key, :value) in pointsByDay.entries) FlSpot(key, value.price)],
      isStepLineChart: true,
      lineChartStepData: const LineChartStepData(
        stepDirection: LineChartStepData.stepDirectionForward,
      ),
      color: colors.primary,
      barWidth: 2,
      dotData: FlDotData(
        checkToShowDot: (spot, _) {
          final point = pointsByDay[spot.x]!;
          return point.changed || identical(point, evolution.latest);
        },
        getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
          radius: 4,
          color: colors.primary,
          strokeWidth: 2,
          strokeColor: colors.surface,
        ),
      ),
    );
    // Holds the price in force at the start until the first purchase of the period.
    final firstDay = daysFromStart(points.first.date);
    final leadIn = firstDay > 0
        ? LineChartBarData(
            spots: [
              FlSpot(0, evolution.startPrice),
              FlSpot(firstDay, evolution.startPrice),
              FlSpot(firstDay, points.first.price),
            ],
            color: colors.primary,
            barWidth: 2,
            dotData: const FlDotData(show: false),
          )
        : null;

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: 'Evolución del precio desde ${formatMonth(start)}. Las compras están en la lista.',
      child: SizedBox(
        height: _height,
        child: LineChart(
          duration: Duration.zero,
          LineChartData(
            minX: 0,
            maxX: span,
            minY: minY,
            maxY: maxY,
            baselineY: flat ? lowest : 0,
            lineBarsData: [bar, if (leadIn != null) leadIn],
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: !flat,
              drawVerticalLine: false,
              horizontalInterval: step,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: colors.outlineVariant, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 52,
                  interval: step,
                  minIncluded: false,
                  maxIncluded: false,
                  getTitlesWidget: (value, meta) {
                    if (flat && (value - lowest).abs() > 1e-6) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(formatPrice(value), style: labelStyle),
                      ),
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  // A one day period has no middle.
                  interval: span < 2 ? span : span / 2,
                  getTitlesWidget: (value, meta) => SideTitleWidget(
                    meta: meta,
                    fitInside:
                        SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
                    child: Text(formatAxisDate(dateAt(value)), style: labelStyle),
                  ),
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              // However far the finger is, the nearest date is selected.
              touchSpotThreshold: double.infinity,
              // fl_chart anchors the tooltip on the highest touched spot of any line, and calls
              // this before reading the spots: drop the lead-in so it never takes it away.
              touchCallback: (_, response) =>
                  response?.lineBarSpots?.removeWhere((spot) => spot.barIndex != 0),
              getTouchedSpotIndicator: (barData, indexes) => barData.isStepLineChart
                  ? defaultTouchedIndicators(barData, indexes)
                  : [for (final _ in indexes) null],
              touchTooltipData: LineTouchTooltipData(
                maxContentWidth: 220,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipColor: (_) => colors.inverseSurface,
                getTooltipItems: (spots) => [
                  for (final spot in spots)
                    spot.barIndex == 0
                        ? LineTooltipItem(
                            _describe(pointsByDay[spot.x]!),
                            TextStyle(color: colors.onInverseSurface),
                          )
                        : null,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Prices, date and stores of a purchase date.
  String _describe(PricePoint point) {
    final prices = {for (final e in point.entries) e.unitPrice}.toList()..sort();
    return [
      prices.map(formatPrice).join(' / '),
      formatDate(point.date),
      ...{for (final e in point.entries) storeLabel(e)},
    ].join('\n');
  }
}
