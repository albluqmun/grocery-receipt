import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/utils/ticket_months.dart';

import '../support/fake_api.dart';

void main() {
  test('groups receipts by month, newest first, keeping their order', () {
    final months = groupByMonth([
      ticket('a', '2026-12-15'),
      ticket('b', '2026-12-01'),
      ticket('c', '2026-11-30'),
      ticket('d', '2025-11-30'),
    ]);
    expect(months.map((m) => m.month),
        [DateTime(2026, 12), DateTime(2026, 11), DateTime(2025, 11)]);
    expect(months.map((m) => m.tickets.map((t) => t.id).join()), ['ab', 'c', 'd']);
  });

  test('no receipts, no months', () => expect(groupByMonth([]), isEmpty));
}
