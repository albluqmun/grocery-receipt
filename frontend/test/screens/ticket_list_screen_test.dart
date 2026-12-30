import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/pump_app.dart';

void main() {
  final list = find.byType(ListView);

  testWidgets('shows place, date and total under a heading per month', (tester) async {
    await pumpApp(
      tester,
      FakeApi(tickets: [
        ticket('t1', '2026-12-15', total: 23.17),
        ticket('t2', '2026-12-05', total: 41.8, locality: 'JEREZ DE LA FRONTERA'),
        ticket('t3', '2026-11-24', total: 57.32, locality: null),
      ]),
      location: '/tickets',
    );
    expect(find.text('diciembre 2026'), findsOneWidget);
    expect(find.text('noviembre 2026'), findsOneWidget);
    expect(find.text('Tomares'), findsOneWidget);
    expect(find.text('15/12/2026'), findsOneWidget);
    expect(find.text('23,17\u00A0€'), findsOneWidget);
    expect(find.text('Jerez de la Frontera'), findsOneWidget);
    expect(find.text('Mercadona'), findsOneWidget); // without locality, the chain
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('loads the next 50 near the end, without repeating the month', (tester) async {
    final api = FakeApi(tickets: [
      for (var i = 0; i < 60; i++) ticket('t$i', '2026-12-15', total: i + 1),
    ]);
    await pumpApp(tester, api, location: '/tickets');
    expect(api.skips, [0]);

    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(api.skips, [0, 50]);

    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('60,00\u00A0€'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(api.skips, [0, 50]);

    await tester.drag(list, const Offset(0, 20000));
    await tester.pumpAndSettle();
    expect(find.text('diciembre 2026'), findsOneWidget);
  });

  testWidgets('keeps loading while the receipts do not fill the window', (tester) async {
    final api = FakeApi(tickets: [
      for (var i = 0; i < 110; i++) ticket('t$i', '2026-12-15', total: i + 1),
    ]);
    await pumpApp(tester, api, location: '/tickets', size: const Size(1200, 9000));
    expect(api.skips, [0, 50, 100]);
    expect(find.text('110,00\u00A0€'), findsOneWidget);
  });

  testWidgets('a receipt added between two pages does not show twice', (tester) async {
    final api = FakeApi(tickets: [
      for (var i = 0; i < 60; i++) ticket('t$i', '2026-12-15', total: i + 1),
    ]);
    await pumpApp(tester, api, location: '/tickets');
    api.tickets = [ticket('new', '2026-12-16', total: 99), ...api.tickets];
    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('50,00\u00A0€', skipOffstage: false), findsOneWidget);
    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('60,00\u00A0€'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a page with nothing new still leads to the next one', (tester) async {
    final api = FakeApi(tickets: [
      for (var i = 0; i < 110; i++) ticket('t$i', '2026-12-15', total: i + 1),
    ]);
    await pumpApp(tester, api, location: '/tickets');
    // A whole page of new receipts pushes the loaded ones into the second page.
    api.tickets = [
      for (var i = 0; i < 50; i++) ticket('new$i', '2026-12-16', total: 500),
      ...api.tickets,
    ];
    for (var i = 0; i < 6; i++) {
      await tester.drag(list, const Offset(0, -20000));
      // Not pumpAndSettle: a stuck spinner would never settle.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('110,00\u00A0€'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a failed page keeps the rest and can be retried', (tester) async {
    final api = FakeApi(tickets: [
      for (var i = 0; i < 60; i++) ticket('t$i', '2026-12-15', total: i + 1),
    ]);
    await pumpApp(tester, api, location: '/tickets');
    api.error = Exception('boom');
    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('Ha ocurrido un error inesperado.'), findsOneWidget);
    expect(find.text('50,00\u00A0€'), findsOneWidget);
    expect(api.skips, [0, 50]); // it does not retry by itself

    api.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('60,00\u00A0€'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('scrolling back to a failed page does not retry by itself', (tester) async {
    final api = FakeApi(tickets: [
      for (var i = 0; i < 60; i++) ticket('t$i', '2026-12-15', total: i + 1),
    ]);
    await pumpApp(tester, api, location: '/tickets');
    api.error = Exception('boom');
    for (final dy in [-20000.0, -20000.0, 20000.0, -20000.0, -20000.0]) {
      await tester.drag(list, Offset(0, dy));
      await tester.pumpAndSettle();
    }
    expect(find.text('Reintentar'), findsOneWidget);
    expect(api.skips, [0, 50]);
  });

  testWidgets('says when there are no receipts', (tester) async {
    await pumpApp(tester, FakeApi(), location: '/tickets');
    expect(find.text('No hay tickets.'), findsOneWidget);
  });

  testWidgets('says when the first page fails', (tester) async {
    await pumpApp(tester, FakeApi()..error = Exception('boom'), location: '/tickets');
    expect(find.text('Ha ocurrido un error inesperado.'), findsOneWidget);
  });
}
