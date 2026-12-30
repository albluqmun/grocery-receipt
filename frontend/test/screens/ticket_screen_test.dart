import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/link.dart';

import '../support/fake_api.dart';
import '../support/pump_app.dart';

void main() {
  final lines = [
    line('p1', 'AGUACATE', 0.41, 3.95, 1.62),
    line('p2', 'LECHE ENTERA', 6, 1.15, 6.9),
    line('p3', 'PAN INTEGRAL', 1, 1.35, 1.35),
    line('p3', 'PAN INTEGRAL', 1, 1.35, 1.35),
  ];

  testWidgets('shows the store, date and total, and what was paid per line', (tester) async {
    await pumpApp(
      tester,
      FakeApi(tickets: [ticket('t1', '2026-12-15')], lines: lines),
      location: '/ticket/t1',
    );
    expect(find.text('Mercadona · Tomares'), findsOneWidget);
    expect(find.text('15/12/2026'), findsOneWidget);
    expect(find.text('23,17\u00A0€'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('1,62\u00A0€'), findsOneWidget);
    expect(find.text('0,410 × 3,95\u00A0€'), findsOneWidget);
    expect(find.text('6,90\u00A0€'), findsOneWidget);
    expect(find.text('6 × 1,15\u00A0€'), findsOneWidget);
    // A quantity of one has no detail, and a repeated product keeps its two rows.
    expect(find.textContaining('×'), findsNWidgets(2));
    expect(find.text('PAN INTEGRAL'), findsNWidgets(2));
  });

  testWidgets('opens the PDF in Drive, in a new tab', (tester) async {
    await pumpApp(
      tester,
      FakeApi(tickets: [ticket('t1', '2026-12-15', driveFileId: 'abc-123')]),
      location: '/ticket/t1',
    );
    final link = tester.widget<Link>(
      find.ancestor(of: find.text('Ver PDF'), matching: find.byType(Link)),
    );
    expect(link.uri.toString(), 'https://drive.google.com/file/d/abc-123/view');
    expect(link.target, LinkTarget.blank);
  });

  testWidgets('has no PDF button without a Drive file', (tester) async {
    await pumpApp(
      tester,
      FakeApi(tickets: [ticket('t1', '2026-12-15', driveFileId: null)]),
      location: '/ticket/t1',
    );
    expect(find.text('Mercadona · Tomares'), findsOneWidget);
    expect(find.text('Ver PDF'), findsNothing);
  });

  testWidgets('says when the receipt does not exist', (tester) async {
    final request = RequestOptions(path: '/tickets/t1');
    final notFound = DioException(
      requestOptions: request,
      type: DioExceptionType.badResponse,
      response: Response(requestOptions: request, statusCode: 404),
    );
    await pumpApp(tester, FakeApi()..error = notFound, location: '/ticket/t1');
    expect(find.text('No se ha encontrado el ticket.'), findsOneWidget);
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      FakeApi(
        tickets: [ticket('t1', '2026-12-15', locality: 'VILLANUEVA DEL ARZOBISPO')],
        lines: [line('p1', 'QUESO LONCHAS TIERNO SIN LACTOSA', 1.235, 112.15, 138.51)],
      ),
      location: '/ticket/t1',
      size: const Size(320, 640),
    );
    expect(find.text('QUESO LONCHAS TIERNO SIN LACTOSA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
