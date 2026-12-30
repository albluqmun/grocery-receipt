import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/main.dart';
import 'package:grocery_receipt/theme.dart';

import 'support/fake_api.dart';
import 'support/pump_app.dart';

void main() {
  testWidgets('renders the home screen as the initial route', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: GroceryReceiptApp()));
    await tester.pumpAndSettle();

    expect(find.text('Grocery Receipt'), findsOneWidget);
    expect(find.text('Ver tickets'), findsOneWidget);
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

  // On web, Flutter rewrites the theme colour of the manifest while it runs.
  testWidgets('the browser theme colour stays navy', (tester) async {
    final titleColors = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'SystemChrome.setApplicationSwitcherDescription') {
        titleColors.add((call.arguments as Map)['primaryColor']);
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    // The last style is global: start from another colour.
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.red));
    await tester.pump();

    await pumpApp(tester, FakeApi(), location: '/tickets');

    expect(titleColors, [AppColors.navy.toARGB32()]);
    expect(SystemChrome.latestStyle?.statusBarColor, AppColors.navy);
  });
}
