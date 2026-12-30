import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/widgets/app_logo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the logo is bundled with the app', () async {
    expect(await rootBundle.loadString('assets/logo.svg'), contains('<svg'));
  });

  testWidgets('draws the logo at the given size', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Center(child: AppLogo(size: 36))));
    await tester.pumpAndSettle();
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(tester.getSize(find.byType(AppLogo)), const Size(36, 36));
    expect(tester.takeException(), isNull);
  });
}
