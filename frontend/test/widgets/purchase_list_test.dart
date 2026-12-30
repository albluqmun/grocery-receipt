import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/models/price_history_entry.dart';
import 'package:grocery_receipt/utils/price_evolution.dart';
import 'package:grocery_receipt/widgets/price_change.dart';
import 'package:grocery_receipt/widgets/purchase_list.dart';

import '../support/purchase.dart';

void main() {
  Future<void> pumpList(
    WidgetTester tester,
    List<PriceHistoryEntry> entries, [
    PricePeriod period = PricePeriod.all,
  ]) {
    return tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PurchaseList(evolution: buildPriceEvolution(entries, period)),
        ),
      ),
    ));
  }

  testWidgets('shows one row per purchase, newest first, with store and count', (tester) async {
    await pumpList(tester, [
      purchase('2026-12-15', 1.15),
      purchase('2026-01-05', 1.15, locality: 'JEREZ DE LA FRONTERA'),
    ]);
    expect(find.text('Compras'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Mercadona · Jerez de la Frontera'), findsOneWidget);
    expect(tester.getTopLeft(find.text('15/12/2026')).dy,
        lessThan(tester.getTopLeft(find.text('05/01/2026')).dy));
    expect(find.byType(PriceChange), findsNothing);
  });

  testWidgets('shows rises and falls against the previous date', (tester) async {
    await pumpList(tester, [
      purchase('2026-03-01', 1.00),
      purchase('2026-02-01', 1.20),
      purchase('2026-01-01', 1.10),
    ]);
    expect(find.byIcon(Icons.arrow_drop_up), findsOneWidget);
    expect(find.byIcon(Icons.arrow_drop_down), findsOneWidget);
    expect(find.text('0,10\u00A0€'), findsOneWidget);
    expect(find.text('0,20\u00A0€'), findsOneWidget);
    expect(find.bySemanticsLabel('sube 0,10\u00A0€'), findsOneWidget);
    expect(find.bySemanticsLabel('baja 0,20\u00A0€'), findsOneWidget);
  });

  testWidgets('never compares lines of the same date with each other', (tester) async {
    await pumpList(tester, [purchase('2026-05-01', 2.50), purchase('2026-05-01', 2.33)]);
    expect(find.text('01/05/2026'), findsNWidgets(2));
    expect(find.byType(PriceChange), findsNothing);
  });

  testWidgets('the oldest row of a year compares with the purchase before it', (tester) async {
    await pumpList(tester, [
      purchase('2026-12-15', 1.15),
      purchase('2026-09-28', 1.15),
      purchase('2025-10-01', 1.05),
    ], PricePeriod.year);
    expect(find.text('01/10/2025'), findsNothing);
    expect(find.text('0,10\u00A0€'), findsOneWidget);
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpList(tester, [
      purchase('2026-12-15', 112.15, locality: 'VILLANUEVA DEL ARZOBISPO'),
      purchase('2026-01-05', 1.05),
    ]);
    expect(tester.takeException(), isNull);
  });
}
