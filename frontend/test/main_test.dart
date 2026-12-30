import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/main.dart';
import 'package:grocery_receipt/theme.dart';

void main() {
  testWidgets('renders the search screen as the initial route', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: GroceryReceiptApp()));
    await tester.pumpAndSettle();

    expect(find.text('Grocery Receipt'), findsOneWidget);
    expect(find.text('Escribe para buscar productos.'), findsOneWidget);
  });

  testWidgets('the app is in Spanish and uses its own colours', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: GroceryReceiptApp()));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(context), const Locale('es'));
    expect(MaterialLocalizations.of(context).closeButtonTooltip, 'Cerrar');
    expect(Theme.of(context).colorScheme.primary, AppColors.blue);
    expect(Theme.of(context).scaffoldBackgroundColor, AppColors.page);
  });
}
