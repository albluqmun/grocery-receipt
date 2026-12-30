import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/models/product.dart';

import '../support/fake_api.dart';
import '../support/pump_app.dart';

void main() {
  const milk = Product(id: 'p1', name: 'LECHE ENTERA', brand: 'Hacendado');
  final field = find.byType(TextField);

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(field, text);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  void expectCover() {
    expect(find.text('Grocery Receipt'), findsOneWidget);
    expect(find.text('Ver tickets'), findsOneWidget);
    expect(find.text('LECHE ENTERA'), findsNothing);
  }

  testWidgets('starts with the logo, the search and the receipts button', (tester) async {
    final api = FakeApi(products: [milk]);
    await pumpApp(tester, api);
    expectCover();
    expect(field, findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(api.searches, isEmpty);
  });

  testWidgets('the first character shrinks the header and keeps the keyboard', (tester) async {
    await pumpApp(tester, FakeApi(products: [milk]));
    await tester.tap(field);
    await tester.pump();
    tester.testTextInput.enterText('l');
    await tester.pump();

    expect(find.text('Grocery Receipt'), findsNothing);
    expect(find.text('Ver tickets'), findsNothing);
    expect(tester.testTextInput.isVisible, isTrue);

    // Typing goes on in the same field.
    tester.testTextInput.enterText('lec');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('lec'), findsOneWidget);
    expect(find.text('LECHE ENTERA'), findsOneWidget);
  });

  testWidgets('does not search with fewer than 3 characters', (tester) async {
    const hint = 'Escribe al menos 3 caracteres.';
    final api = FakeApi(products: [milk]);
    await pumpApp(tester, api);

    await search(tester, ' le ');
    expect(find.text(hint), findsOneWidget);
    expect(find.text('Sin resultados.'), findsNothing);
    expect(api.searches, isEmpty);

    // The third character: still in the debounce, so neither the hint nor "Sin resultados.".
    await tester.enterText(field, 'lec');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(hint), findsNothing);
    expect(find.text('Sin resultados.'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('LECHE ENTERA'), findsOneWidget);

    // Deleting back to two hides the results at once and keeps the text.
    await tester.enterText(field, 'le');
    await tester.pump();
    expect(find.text(hint), findsOneWidget);
    expect(find.text('LECHE ENTERA'), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('le'), findsOneWidget);
    expect(api.searches, ['lec']);
  });

  testWidgets('clearing by hand, with the button or with the logo brings the cover back',
      (tester) async {
    await pumpApp(tester, FakeApi(products: [milk]));
    for (final clear in [
      () => tester.enterText(field, ''),
      () => tester.tap(find.byTooltip('Borrar')),
      () => tester.tap(find.byTooltip('Ir a la portada')),
    ]) {
      await search(tester, 'leche');
      expect(find.text('LECHE ENTERA'), findsOneWidget);
      await clear();
      await tester.pumpAndSettle();
      expectCover();
    }
  });

  testWidgets('only spaces are not a search', (tester) async {
    final api = FakeApi(products: [milk]);
    await pumpApp(tester, api);
    await search(tester, '   ');
    expectCover();
    expect(api.searches, isEmpty);
  });

  testWidgets('says when there are no results', (tester) async {
    await pumpApp(tester, FakeApi());
    await search(tester, 'nada');
    expect(find.text('Sin resultados.'), findsOneWidget);
  });

  testWidgets('says when the search fails', (tester) async {
    await pumpApp(tester, FakeApi()..error = Exception('boom'));
    await search(tester, 'leche');
    expect(find.text('Ha ocurrido un error inesperado.'), findsOneWidget);
  });

  testWidgets('says when there are more results than shown, and only then', (tester) async {
    const notice = 'Se muestran los 100 primeros. Escribe algo más para afinar.';
    final api = FakeApi(
      products: [for (var i = 0; i < 100; i++) Product(id: 'p$i', name: 'QUESO $i')],
      productTotal: 101,
    );
    await pumpApp(tester, api);
    await search(tester, 'queso');
    await tester.scrollUntilVisible(find.text(notice), 500,
        scrollable: find.byType(Scrollable).last);
    expect(find.text(notice), findsOneWidget);

    api.productTotal = 100;
    await search(tester, 'queso ');
    await search(tester, 'ques');
    await tester.drag(find.byType(ListView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('QUESO 99'), findsOneWidget);
    expect(find.text(notice), findsNothing);
  });

  testWidgets('everything is reachable on a phone held sideways', (tester) async {
    await pumpApp(tester, FakeApi(products: [milk]), size: const Size(640, 320));
    await tester.scrollUntilVisible(find.text('Ver tickets'), 100,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Ver tickets'));
    await tester.pumpAndSettle();
    expect(find.text('No hay tickets.'), findsOneWidget);
  });
}
