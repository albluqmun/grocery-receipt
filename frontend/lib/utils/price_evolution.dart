import 'dart:math';

import '../models/price_history_entry.dart';

enum PricePeriod { year, all }

/// One purchase date.
class PricePoint {
  final DateTime date;

  /// Lowest price of the date.
  final double price;

  /// Price of the previous date, even if that date is outside the period.
  final double? previousPrice;

  /// Every line of the date, in API order.
  final List<PriceHistoryEntry> entries;

  const PricePoint({
    required this.date,
    required this.price,
    required this.previousPrice,
    required this.entries,
  });

  bool get changed => previousPrice != null && previousPrice != price;

  bool get rose => previousPrice != null && previousPrice! < price;
}

class PriceEvolution {
  /// Oldest first, never empty.
  final List<PricePoint> points;

  /// Left edge of the period.
  final DateTime start;

  /// Price in force at [start].
  final double startPrice;

  const PriceEvolution({required this.points, required this.start, required this.startPrice});

  PricePoint get latest => points.last;

  /// Number of purchase lines, not of dates.
  int get purchaseCount => points.fold(0, (count, p) => count + p.entries.length);

  double get difference => priceDifference(startPrice, latest.price);

  /// Absolute and rounded. Zero when there is no start price to compare with.
  int get percentage => startPrice == 0 ? 0 : (difference / startPrice * 100).abs().round();

  bool get neverChanged => points.every((p) => p.price == startPrice);
}

/// `to - from`, rounded to cents.
double priceDifference(double from, double to) => ((to - from) * 100).round() / 100;

/// Calendar days since the epoch, not affected by clock changes.
int dayNumber(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// [entries] must be newest first, as the API returns them.
bool hasMoreThanAYear(List<PriceHistoryEntry> entries) =>
    entries.isNotEmpty && dayNumber(entries.first.date) - dayNumber(entries.last.date) > 365;

/// [entries] must be newest first and not empty.
///
/// [PricePeriod.year] is the 365 days that end on the last purchase, and it means
/// everything when the history is not longer than that.
PriceEvolution buildPriceEvolution(List<PriceHistoryEntry> entries, PricePeriod period) {
  final byDate = <DateTime, List<PriceHistoryEntry>>{};
  for (final entry in entries) {
    byDate.putIfAbsent(entry.date, () => []).add(entry);
  }

  final points = <PricePoint>[];
  for (final date in byDate.keys.toList().reversed) {
    final lines = byDate[date]!;
    points.add(PricePoint(
      date: date,
      price: lines.map((e) => e.unitPrice).reduce(min),
      previousPrice: points.isEmpty ? null : points.last.price,
      entries: lines,
    ));
  }

  if (period == PricePeriod.all || !hasMoreThanAYear(entries)) {
    return PriceEvolution(
      points: points,
      start: points.first.date,
      startPrice: points.first.price,
    );
  }

  final last = points.last.date;
  final start = DateTime(last.year, last.month, last.day - 365);
  final inPeriod = points.where((p) => !p.date.isBefore(start)).toList();
  final first = inPeriod.first;
  return PriceEvolution(
    points: inPeriod,
    start: start,
    // Nothing bought on the first day: the price of the purchase before it still holds.
    startPrice: first.date == start ? first.price : first.previousPrice!,
  );
}
