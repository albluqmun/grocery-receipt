import 'package:fl_chart/fl_chart.dart';
// Not exported: the only way to see whether a tooltip is showing.
import 'package:fl_chart/src/chart/line_chart/line_chart_renderer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/models/price_history_entry.dart';
import 'package:grocery_receipt/widgets/price_chart.dart';
import 'package:grocery_receipt/widgets/price_history_section.dart';
import 'package:grocery_receipt/widgets/purchase_list.dart';

import '../support/purchase.dart';

void main() {
  final history = [
    purchase('2026-12-15', 1.15),
    purchase('2026-09-28', 1.15),
    purchase('2025-10-01', 1.05),
    purchase('2024-06-10', 0.95),
  ];

  Future<void> pumpSection(WidgetTester tester, List<PriceHistoryEntry> entries) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: PriceHistorySection(entries: entries)),
      ),
    ));
    await tester.pump();
  }

  testWidgets('no purchases', (tester) async {
    await pumpSection(tester, const []);
    expect(find.text('Sin histórico de compras.'), findsOneWidget);
    expect(find.byType(PriceChart), findsNothing);
  });

  testWidgets('one purchase: price, date and store, without chart or list', (tester) async {
    await pumpSection(tester, [purchase('2026-12-15', 1.60)]);
    expect(find.text('1,60\u00A0€'), findsOneWidget);
    expect(find.text('15/12/2026'), findsOneWidget);
    expect(find.text('Mercadona · Tomares'), findsOneWidget);
    expect(find.text('Solo una compra. La gráfica aparecerá con la segunda.'), findsOneWidget);
    expect(find.byType(PriceChart), findsNothing);
    expect(find.byType(PurchaseList), findsNothing);
  });

  testWidgets('several lines on one date: list without chart', (tester) async {
    await pumpSection(tester, [purchase('2026-05-01', 2.50), purchase('2026-05-01', 2.33)]);
    expect(find.text('La gráfica aparecerá cuando lo compres otro día.'), findsOneWidget);
    expect(find.byType(PriceChart), findsNothing);
    expect(find.byType(PurchaseList), findsOneWidget);
    expect(find.text('2,33\u00A0€'), findsNWidgets(2)); // header and list
  });

  testWidgets('the period changes the summary, the chart and the list', (tester) async {
    await pumpSection(tester, history);
    expect(find.text('0,20\u00A0€ (21 %) desde jun 2024'), findsOneWidget);
    expect(find.text('10/06/2024'), findsOneWidget);

    await tester.tap(find.text('1 año'));
    await tester.pumpAndSettle();
    expect(find.text('0,10\u00A0€ (10 %) desde dic 2025'), findsOneWidget);
    expect(find.text('10/06/2024'), findsNothing);
    expect(tester.widget<PriceChart>(find.byType(PriceChart)).evolution.points, hasLength(2));

    await tester.tap(find.text('Todo'));
    await tester.pumpAndSettle();
    expect(find.text('10/06/2024'), findsOneWidget);
  });

  testWidgets('hides the period with a year of history or less', (tester) async {
    await pumpSection(tester, [purchase('2026-05-01', 1.20), purchase('2026-01-01', 1.10)]);
    expect(find.byType(PriceChart), findsOneWidget);
    expect(find.text('1 año'), findsNothing);
  });

  testWidgets('says when the price never changed or came back', (tester) async {
    await pumpSection(tester, [purchase('2026-05-01', 1), purchase('2026-01-01', 1)]);
    expect(find.text('Sin cambios desde ene 2026'), findsOneWidget);

    await pumpSection(tester,
        [purchase('2026-05-01', 1), purchase('2026-03-01', 2), purchase('2026-01-01', 1)]);
    expect(find.text('Igual que en ene 2026'), findsOneWidget);
  });

  // On web and desktop a tap leaves the tooltip open, so it outlives the period it came from.
  testWidgets('switching the period forgets the touched spot', (tester) async {
    await pumpSection(tester, history);
    for (final period in ['1 año', 'Todo']) {
      final chart = tester.getRect(find.byType(LineChart));
      await tester.tapAt(chart.centerRight - const Offset(5, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text(period));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.widget<LineChartLeaf>(find.byType(LineChartLeaf)).data.showingTooltipIndicators,
        isEmpty,
      );
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
