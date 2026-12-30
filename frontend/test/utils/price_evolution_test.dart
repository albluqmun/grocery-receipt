import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/utils/price_evolution.dart';

import '../support/purchase.dart';

void main() {
  final history = [
    purchase('2026-12-15', 1.15),
    purchase('2026-09-28', 1.15),
    purchase('2025-10-01', 1.05),
    purchase('2024-06-10', 0.95),
  ];

  test('all: points oldest first, from the first purchase', () {
    final ev = buildPriceEvolution(history, PricePeriod.all);
    expect(ev.points.map((p) => p.price), [0.95, 1.05, 1.15, 1.15]);
    expect(ev.points.map((p) => p.previousPrice), [null, 0.95, 1.05, 1.15]);
    expect(ev.points.map((p) => p.changed), [false, true, true, false]);
    expect(ev.start, DateTime(2024, 6, 10));
    expect(ev.startPrice, 0.95);
    expect(ev.latest.date, DateTime(2026, 12, 15));
    expect(ev.difference, 0.20);
    expect(ev.percentage, 21);
    expect(ev.purchaseCount, 4);
  });

  test('year: the 365 days before the last purchase, starting at the price then in force', () {
    final ev = buildPriceEvolution(history, PricePeriod.year);
    expect(ev.start, DateTime(2025, 12, 15));
    expect(ev.startPrice, 1.05);
    expect(ev.points.map((p) => p.date), [DateTime(2026, 9, 28), DateTime(2026, 12, 15)]);
    expect(ev.points.first.previousPrice, 1.05);
    expect(ev.points.first.changed, isTrue);
    expect(ev.difference, 0.10);
    expect(ev.percentage, 10);
    expect(ev.purchaseCount, 2);
  });

  test('year: falls back to everything when the history is a year or shorter', () {
    final ev = buildPriceEvolution(
        [purchase('2026-05-01', 2), purchase('2026-01-01', 1)], PricePeriod.year);
    expect(ev.start, DateTime(2026, 1, 1));
    expect(ev.points, hasLength(2));
  });

  test('more than a year means over 365 calendar days, even across a clock change', () {
    expect(hasMoreThanAYear([purchase('2026-03-30', 1), purchase('2025-03-30', 1)]), isFalse);
    expect(hasMoreThanAYear([purchase('2026-03-30', 1), purchase('2025-03-29', 1)]), isTrue);
    expect(hasMoreThanAYear([purchase('2026-03-30', 1)]), isFalse);
  });

  test('several prices on one date: the lowest stands for it, every line is kept', () {
    final ev = buildPriceEvolution([
      purchase('2026-05-01', 2.50),
      purchase('2026-05-01', 2.33),
      purchase('2026-01-01', 2.40),
    ], PricePeriod.all);
    expect(ev.points, hasLength(2));
    expect(ev.latest.price, 2.33);
    expect(ev.latest.previousPrice, 2.40);
    expect(ev.latest.entries.map((e) => e.unitPrice), [2.50, 2.33]);
    expect(ev.purchaseCount, 3);
  });

  test('neverChanged tells a flat history from one that came back to its first price', () {
    final flat = buildPriceEvolution(
        [purchase('2026-05-01', 1), purchase('2026-01-01', 1)], PricePeriod.all);
    final back = buildPriceEvolution(
        [purchase('2026-05-01', 1), purchase('2026-03-01', 2), purchase('2026-01-01', 1)],
        PricePeriod.all);
    expect((flat.neverChanged, flat.difference), (true, 0));
    expect((back.neverChanged, back.difference), (false, 0));
  });

  test('a start price of zero gives no percentage instead of failing', () {
    final ev = buildPriceEvolution(
        [purchase('2026-05-01', 1), purchase('2026-01-01', 0)], PricePeriod.all);
    expect(ev.percentage, 0);
  });
}
