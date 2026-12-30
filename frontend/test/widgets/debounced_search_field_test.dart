import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/widgets/debounced_search_field.dart';

void main() {
  late TextEditingController controller;
  late List<String> values;

  setUp(() {
    controller = TextEditingController();
    values = [];
  });
  tearDown(() => controller.dispose());

  Future<void> pumpField(WidgetTester tester) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DebouncedSearchField(
              controller: controller,
              debounce: const Duration(milliseconds: 100),
              onChanged: values.add,
            ),
          ),
        ),
      );

  testWidgets('debounces onChanged callbacks', (tester) async {
    await pumpField(tester);
    await tester.enterText(find.byType(TextField), 'l');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.enterText(find.byType(TextField), 'le');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.enterText(find.byType(TextField), 'leche');
    expect(values, isEmpty);

    await tester.pump(const Duration(milliseconds: 150));
    expect(values, ['leche']);
  });

  testWidgets('cancels pending debounce on dispose', (tester) async {
    await pumpField(tester);
    await tester.enterText(find.byType(TextField), 'leche');
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pump(const Duration(milliseconds: 150));
    expect(values, isEmpty);
  });

  testWidgets('the clear button reports at once and drops the pending search', (tester) async {
    await pumpField(tester);
    expect(find.byTooltip('Borrar'), findsNothing);

    await tester.enterText(find.byType(TextField), 'leche');
    await tester.pump();
    await tester.tap(find.byTooltip('Borrar'));
    await tester.pump(const Duration(milliseconds: 150));

    expect(controller.text, isEmpty);
    expect(values, ['']);
    expect(find.byTooltip('Borrar'), findsNothing);
  });

  testWidgets('does not take the focus on arrival', (tester) async {
    await pumpField(tester);
    expect(tester.widget<TextField>(find.byType(TextField)).autofocus, isFalse);
  });
}
