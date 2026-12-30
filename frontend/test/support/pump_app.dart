import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/main.dart';
import 'package:grocery_receipt/providers/api.dart';
import 'package:grocery_receipt/router.dart';

import 'fake_api.dart';

/// Starts the whole app at [location], on a phone, with [api] behind it.
Future<void> pumpApp(
  WidgetTester tester,
  FakeApi api, {
  String location = '/',
  Size size = const Size(360, 740),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // The router is global: leave it as the next test expects it.
  addTearDown(() => appRouter.go('/'));
  appRouter.go(location);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [apiServiceProvider.overrideWithValue(api)],
      child: const GroceryReceiptApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// What the browser shows in its address bar, without the `#`.
String currentUrl() => appRouter.routeInformationProvider.value.uri.toString();
