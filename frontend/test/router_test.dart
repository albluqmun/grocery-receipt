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
    for (final location in ['/ticket/t1']) {
      await pumpApp(tester, sampleApi(), location: location);
      await tap(tester, logo);
      expect(currentUrl(), '/');
    }
  });

  testWidgets('back goes home after opening a URL directly', (tester) async {
    for (final location in ['/ticket/t1']) {
      await pumpApp(tester, sampleApi(), location: location);
      expect(currentUrl(), location);
      await tap(tester, back);
      expect(currentUrl(), '/');
    }
  });
}
