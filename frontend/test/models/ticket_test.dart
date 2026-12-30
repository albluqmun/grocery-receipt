import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/models/ticket.dart';

void main() {
  final json = {
    'id': 't1',
    'date': '2026-12-15',
    'supermarket': {'name': 'MERCADONA', 'locality': 'TOMARES'},
    'total': '23.17',
    'drive_file_id': 'abc',
    'lines': [
      {
        'id': 'l1',
        'product_id': 'p1',
        'product_name': 'LECHE ENTERA',
        'quantity': '6.000',
        'unit_price': '1.15',
        'line_total': '6.90',
      },
    ],
  };

  test('parses a receipt with its lines', () {
    final detail = TicketDetail.fromJson(json);
    expect(detail.ticket.id, 't1');
    expect(detail.ticket.date, DateTime(2026, 12, 15));
    expect(detail.ticket.supermarketName, 'MERCADONA');
    expect(detail.ticket.supermarketLocality, 'TOMARES');
    expect(detail.ticket.total, 23.17);
    expect(detail.ticket.driveFileId, 'abc');
    final line = detail.lines.single;
    expect((line.productId, line.productName), ('p1', 'LECHE ENTERA'));
    expect((line.quantity, line.unitPrice, line.lineTotal), (6, 1.15, 6.9));
  });

  test('tolerates a missing locality and Drive file', () {
    final ticket = Ticket.fromJson({
      ...json,
      'supermarket': {'name': 'MERCADONA', 'locality': null},
      'drive_file_id': null,
    });
    expect(ticket.supermarketLocality, isNull);
    expect(ticket.driveFileId, isNull);
  });
}
