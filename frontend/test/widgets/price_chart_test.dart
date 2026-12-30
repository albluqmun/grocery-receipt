import 'package:fl_chart/fl_chart.dart';
// Not exported: the only way to see which spots a real touch selects.
import 'package:fl_chart/src/chart/line_chart/line_chart_renderer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/models/price_history_entry.dart';
import 'package:grocery_receipt/theme.dart';
import 'package:grocery_receipt/utils/price_evolution.dart';
import 'package:grocery_receipt/widgets/price_chart.dart';

import '../support/purchase.dart';

void main() {
  Future<LineChartData> pumpChart(
    WidgetTester tester,
    List<PriceHistoryEntry> entries, [
    PricePeriod period = PricePeriod.all,
  ]) async {
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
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
    final bar = (await pumpChart(tester, sampleHistory)).lineBarsData.single;
    expect(bar.isStepLineChart, isTrue);
    expect(bar.lineChartStepData.stepDirection, LineChartStepData.stepDirectionForward);
    expect(bar.spots.map((s) => s.y), [0.95, 1.05, 1.15, 1.15]);
    expect(bar.spots.first.x, 0);
    expect(bar.spots.last.x, 918);
  });

  testWidgets('shows dots only on price changes and on the last purchase', (tester) async {
    final entries = [purchase('2026-12-20', 1.15), ...sampleHistory];
    final bar = (await pumpChart(tester, entries)).lineBarsData.single;
    expect(visibleDots(bar), [false, true, true, false, true]);
  });

  testWidgets('dots are orange on a rise, green on a fall and white without a change',
      (tester) async {
    final bar = (await pumpChart(tester, [
      purchase('2026-12-20', 1.05),
      purchase('2026-12-15', 1.05),
      purchase('2026-09-28', 1.15),
      purchase('2026-01-10', 0.95),
    ]))
        .lineBarsData
        .single;
    Color dot(int i) =>
        (bar.dotData.getDotPainter(bar.spots[i], 0, bar, i) as FlDotCirclePainter).color;
    expect([dot(1), dot(2), dot(3)], [AppColors.rise, AppColors.fall, Colors.white]);
    expect(bar.color, AppColors.navy);
  });

  testWidgets('shows three dates and price labels', (tester) async {
    await pumpChart(tester, sampleHistory);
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
    final data = await pumpChart(tester, sampleHistory, PricePeriod.year);
    final bar = data.lineBarsData.single;
    expect(bar.spots, const [FlSpot(0, 1.05), FlSpot(287, 1.15), FlSpot(365, 1.15)]);
    expect(visibleDots(bar), [false, true, true]);
  });

  testWidgets('one year works with a single purchase inside it', (tester) async {
    final data = await pumpChart(
        tester, [purchase('2026-05-01', 3), purchase('2023-01-01', 2)], PricePeriod.year);
    expect(tester.takeException(), isNull);
    expect(data.lineBarsData.single.spots, const [FlSpot(0, 2), FlSpot(365, 3)]);
  });

  testWidgets('the tooltip shows the price, date and store', (tester) async {
    final data = await pumpChart(tester, sampleHistory, PricePeriod.year);
    final bar = data.lineBarsData.single;
    final items = data.lineTouchData.touchTooltipData
        .getTooltipItems([LineBarSpot(bar, 0, bar.spots.last)]);
    expect(items.single!.text, '1,15\u00A0€\n15/12/2026\nMercadona · Tomares');
  });

  testWidgets('touch selects the nearest purchase date, never the start of the line',
      (tester) async {
    // The price fell before the year started, so the line starts higher than any purchase.
    await pumpChart(
      tester,
      [purchase('2026-05-01', 1), purchase('2025-08-01', 1), purchase('2023-01-01', 3)],
      PricePeriod.year,
    );
    final chart = tester.getRect(find.byType(LineChart));
    // Just inside both ends of the plot, which starts right of the price labels.
    for (final (dx, day) in [(chart.left + 53, 92), (chart.right - 5, 365)]) {
      final gesture = await tester.startGesture(Offset(dx, chart.center.dy));
      await tester.pump(const Duration(milliseconds: 200));

      final shown = tester
          .widget<LineChartLeaf>(find.byType(LineChartLeaf))
          .data
          .showingTooltipIndicators
          .single
          .showingSpots;
      expect(shown.map((s) => (s.x, s.y)), [(day, 1)]);

      await gesture.up();
      await tester.pump();
    }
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
    await pumpChart(tester, sampleHistory);
    await tester.drag(find.byType(LineChart), const Offset(0, -150));
    await tester.pumpAndSettle();
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(page.position.pixels, greaterThan(100));
  });
}
