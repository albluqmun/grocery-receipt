import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/widgets/product_picture.dart';

void main() {
  const small = ValueKey('product-picture');
  const large = ValueKey('large-picture');

  Future<void> pumpPicture(WidgetTester tester, String? url) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(MaterialApp(home: Scaffold(body: ProductPicture(url: url))));
  }

  // Network images always fail in widget tests: these check the box, not its content.
  testWidgets('tapping the picture shows it across the screen, tapping again closes it',
      (tester) async {
    await pumpPicture(tester, 'https://example.com/p.jpg');
    expect(find.bySemanticsLabel('Ampliar imagen'), findsOneWidget);

    await tester.tap(find.byKey(small));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(large)).width, 328);

    await tester.tap(find.byKey(large));
    await tester.pumpAndSettle();
    expect(find.byKey(large), findsNothing);
  });

  // A picture set by hand can be on a site that does not allow CORS.
  testWidgets('can show pictures from any site, small and large', (tester) async {
    await pumpPicture(tester, 'https://example.com/p.jpg');
    await tester.tap(find.byKey(small));
    await tester.pumpAndSettle();
    final images = tester.widgetList<Image>(find.byType(Image)).map((i) => i.image as NetworkImage);
    expect(images.map((i) => i.webHtmlElementStrategy),
        [WebHtmlElementStrategy.fallback, WebHtmlElementStrategy.fallback]);
  });

  testWidgets('the close button closes it', (tester) async {
    await pumpPicture(tester, 'https://example.com/p.jpg');
    await tester.tap(find.byKey(small));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.byKey(large), findsNothing);
  });

  testWidgets('without a picture there is nothing to open', (tester) async {
    await pumpPicture(tester, null);
    expect(find.byIcon(Icons.shopping_bag_outlined), findsOneWidget);
    expect(find.bySemanticsLabel('Ampliar imagen'), findsNothing);

    await tester.tap(find.byKey(small));
    await tester.pumpAndSettle();
    expect(find.byKey(large), findsNothing);
  });
}
