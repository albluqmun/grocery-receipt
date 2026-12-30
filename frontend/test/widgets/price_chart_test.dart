import 'package:fl_chart/fl_chart.dart';
// Not exported: the only way to see which spots a real touch selects.
import 'package:fl_chart/src/chart/line_chart/line_chart_renderer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/models/price_history_entry.dart';
import 'package:grocery_receipt/utils/price_evolution.dart';
import 'package:grocery_receipt/widgets/price_chart.dart';

import '../support/purchase.dart';

void main() {
  final history = [
    purchase('2026-12-15', 1.15),
    purchase('2026-09-28', 1.15),
    purchase('2025-10-01', 1.05),
    purchase('2024-06-10', 0.95),
  ];

  Future<LineChartData> pumpChart(
    WidgetTester tester,
    List<PriceHistoryEntry> entries, [
    PricePeriod period = PricePeriod.all,
  ]) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              PriceChart(evolution: buildPriceEvolution(entries, period)),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    ));
    await tester.pump();
    return tester.widget<LineChart>(find.byType(LineChart)).data;
  }

  List<bool> visibleDots(LineChartBarData bar) =>
      [for (final spot in bar.spots) bar.dotData.show && bar.dotData.checkToShowDot(spot, bar)];

  testWidgets('holds each price until the next purchase', (tester) async {
    final bar = (await pumpChart(tester, history)).lineBarsData.single;
    expect(bar.isStepLineChart, isTrue);
    expect(bar.lineChartStepData.stepDirection, LineChartStepData.stepDirectionForward);
    expect(bar.spots.map((s) => s.y), [0.95, 1.05, 1.15, 1.15]);
    expect(bar.spots.first.x, 0);
    expect(bar.spots.last.x, 918);
  });

  testWidgets('shows dots only on price changes and on the last purchase', (tester) async {
    final entries = [purchase('2026-12-20', 1.15), ...history];
    final bar = (await pumpChart(tester, entries)).lineBarsData.single;
    expect(visibleDots(bar), [false, true, true, false, true]);
  });

  testWidgets('shows three dates and price labels', (tester) async {
    await pumpChart(tester, history);
    for (final label in ['jun 24', 'sep 25', 'dic 26', '1,00\u00A0€', '1,10\u00A0€']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.textContaining(RegExp(r'^[a-z]{3} \d\d$')), findsNWidgets(3));
  });

  testWidgets('labels days when the months would repeat', (tester) async {
    await pumpChart(tester, [purchase('2026-12-20', 1.20), purchase('2026-11-05', 1.10)]);
    for (final label in ['5 nov', '28 nov', '20 dic']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('purchases a day apart have two date labels', (tester) async {
    await pumpChart(tester, [purchase('2026-12-20', 1.20), purchase('2026-12-19', 1.10)]);
    expect(find.text('19 dic'), findsOneWidget);
    expect(find.text('20 dic'), findsOneWidget);
  });

  testWidgets('a change of one cent still has price labels', (tester) async {
    await pumpChart(tester, [purchase('2026-05-01', 1.03), purchase('2026-01-01', 1.02)]);
    expect(find.text('1,02\u00A0€'), findsOneWidget);
    expect(find.text('1,04\u00A0€'), findsOneWidget);
  });

  testWidgets('a price that never changed has a single label', (tester) async {
    await pumpChart(tester, [purchase('2026-05-01', 0.75), purchase('2026-01-01', 0.75)]);
    expect(find.textContaining('€'), findsOneWidget);
    expect(find.text('0,75\u00A0€'), findsOneWidget);
  });

  testWidgets('one year starts at the left edge with the price then in force', (tester) async {
    final data = await pumpChart(tester, history, PricePeriod.year);
    final [_, leadIn] = data.lineBarsData;
    expect(leadIn.spots, const [FlSpot(0, 1.05), FlSpot(287, 1.05), FlSpot(287, 1.15)]);
    expect(visibleDots(leadIn), [false, false, false]);
  });

  testWidgets('one year works with a single purchase inside it', (tester) async {
    final data = await pumpChart(
        tester, [purchase('2026-05-01', 3), purchase('2023-01-01', 2)], PricePeriod.year);
    expect(tester.takeException(), isNull);
    expect(data.lineBarsData.first.spots, const [FlSpot(365, 3)]);
  });

  testWidgets('touch selects the nearest purchase date, never the lead-in line', (tester) async {
    final data = await pumpChart(tester, history, PricePeriod.year);
    final touch = data.lineTouchData;
    final [bar, leadIn] = data.lineBarsData;
    expect(touch.touchSpotThreshold, double.infinity);
    final items = touch.touchTooltipData.getTooltipItems([
      LineBarSpot(bar, 0, bar.spots.last),
      LineBarSpot(leadIn, 1, leadIn.spots.first),
    ]);
    expect(items.first!.text, '1,15\u00A0€\n15/12/2026\nMercadona · Tomares');
    expect(items.last, isNull);
    expect(touch.getTouchedSpotIndicator(leadIn, [0]), [null]);
  });

  testWidgets('the tooltip is never anchored on the lead-in line', (tester) async {
    // The price fell before the year started, so the lead-in is the highest line.
    await pumpChart(
      tester,
      [purchase('2026-05-01', 1), purchase('2025-08-01', 1), purchase('2023-01-01', 3)],
      PricePeriod.year,
    );
    final chart = tester.getRect(find.byType(LineChart));
    final gesture = await tester.startGesture(chart.centerRight - const Offset(5, 0));
    await tester.pump(const Duration(milliseconds: 200));

    final shown = tester
        .widget<LineChartLeaf>(find.byType(LineChartLeaf))
        .data
        .showingTooltipIndicators
        .single
        .showingSpots;
    expect(shown.map((s) => (s.barIndex, s.y)), [(0, 1)]);

    await gesture.up();
  });

  testWidgets('the tooltip lists every price of the date, lowest first', (tester) async {
    final data = await pumpChart(tester, [
      purchase('2026-05-01', 2.50),
      purchase('2026-05-01', 2.33),
      purchase('2026-01-01', 2.40),
    ]);
    final bar = data.lineBarsData.single;
    final items = data.lineTouchData.touchTooltipData
        .getTooltipItems([LineBarSpot(bar, 0, bar.spots.last)]);
    expect(items.single!.text, startsWith('2,33\u00A0€ / 2,50\u00A0€\n'));
  });

  testWidgets('dragging up on the chart scrolls the page', (tester) async {
    await pumpChart(tester, history);
    await tester.drag(find.byType(LineChart), const Offset(0, -150));
    await tester.pumpAndSettle();
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(page.position.pixels, greaterThan(100));
  });
}
