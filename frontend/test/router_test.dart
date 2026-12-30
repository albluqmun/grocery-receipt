import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/models/product.dart';

import 'support/fake_api.dart';
import 'support/pump_app.dart';
import 'support/purchase.dart';

void main() {
  final back = find.byTooltip('Atrás');
  final logo = find.byTooltip('Ir a la portada');

  FakeApi sampleApi() => FakeApi(
        tickets: [ticket('t1', '2026-12-15'), ticket('t2', '2026-09-28')],
        lines: [line('p1', 'LECHE ENTERA', 6, 1.15, 6.9)],
        history: [
          purchase('2026-12-15', 1.15, ticketId: 't1'),
          purchase('2026-09-28', 1.05, ticketId: 't2'),
        ],
        products: const [Product(id: 'p1', name: 'LECHE ENTERA')],
      );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('the logo goes home from any screen', (tester) async {
    for (final location in ['/tickets', '/ticket/t1', '/product/p1']) {
      await pumpApp(tester, sampleApi(), location: location);
      await tap(tester, logo);
      expect(currentUrl(), '/');
      expect(find.text('Ver tickets'), findsOneWidget);
    }
  });

  testWidgets('back goes home after opening a URL directly', (tester) async {
    for (final location in ['/tickets', '/ticket/t1', '/product/p1']) {
      await pumpApp(tester, sampleApi(), location: location);
      expect(currentUrl(), location);
      await tap(tester, back);
      expect(currentUrl(), '/');
    }
  });

  testWidgets('back to the receipts keeps the pages loaded and the position', (tester) async {
    final api = FakeApi(tickets: [
      for (var i = 0; i < 60; i++) ticket('t$i', '2026-12-15', total: i + 1),
    ]);
    await pumpApp(tester, api, location: '/tickets');
    for (var i = 0; i < 2; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -20000));
      await tester.pumpAndSettle();
    }
    await tap(tester, find.text('60,00\u00A0€'));
    expect(currentUrl(), '/ticket/t59');
    await tap(tester, back);
    expect(find.text('60,00\u00A0€'), findsOneWidget);
    expect(api.skips, [0, 50]);
  });

  testWidgets('goes from a receipt to its product and to another receipt, and back',
      (tester) async {
    await pumpApp(tester, sampleApi(), location: '/tickets');
    await tap(tester, find.text('15/12/2026'));
    expect(currentUrl(), '/ticket/t1');
    await tap(tester, find.text('LECHE ENTERA'));
    expect(currentUrl(), '/product/p1');
    await tap(tester, find.text('28/09/2026'));
    expect(currentUrl(), '/ticket/t2');

    for (final url in ['/product/p1', '/ticket/t1', '/tickets', '/']) {
      await tap(tester, back);
      expect(currentUrl(), url);
    }
  });

  testWidgets('a product bought once still opens its receipt', (tester) async {
    final api = sampleApi()..history = [purchase('2026-12-15', 1.15, ticketId: 't1')];
    await pumpApp(tester, api, location: '/product/p1');
    await tap(tester, find.text('15/12/2026'));
    expect(currentUrl(), '/ticket/t1');
  });

  testWidgets('back from a product keeps the search, the logo clears it', (tester) async {
    await pumpApp(tester, sampleApi());
    await tester.enterText(find.byType(TextField), 'leche');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tap(tester, find.text('LECHE ENTERA'));
    expect(currentUrl(), '/product/p1');

    await tap(tester, back);
    expect(find.text('leche'), findsOneWidget);
    expect(find.text('LECHE ENTERA'), findsOneWidget);

    await tap(tester, find.text('LECHE ENTERA'));
    await tap(tester, logo);
    expect(find.text('leche'), findsNothing);
    expect(find.text('Ver tickets'), findsOneWidget);
  });
}
