import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/utils/formatters.dart';

import '../support/purchase.dart';

void main() {
  test('formats prices and dates in Spanish', () {
    expect(formatPrice(2.6), '2,60\u00A0€');
    expect(formatDate(DateTime(2026, 1, 5)), '05/01/2026');
    expect(formatMonth(DateTime(2024, 9, 1)), 'sep 2024');
    expect(formatShortMonth(DateTime(2024, 9, 1)), 'sep 24');
  });

  test('capitalizes names, keeping Spanish connectors in lower case', () {
    expect(capitalizeName('MERCADONA'), 'Mercadona');
    expect(capitalizeName('JEREZ DE LA FRONTERA'), 'Jerez de la Frontera');
    expect(capitalizeName('LA RINCONADA'), 'La Rinconada');
    expect(capitalizeName('ÉCIJA'), 'Écija');
    expect(capitalizeName('  VILLA  NUEVA '), 'Villa Nueva');
    expect(capitalizeName(''), '');
  });

  test('store label omits a missing locality', () {
    expect(storeLabel(purchase('2026-01-05', 1)), 'Mercadona · Tomares');
    expect(storeLabel(purchase('2026-01-05', 1, locality: null)), 'Mercadona');
    expect(storeLabel(purchase('2026-01-05', 1, locality: ' ')), 'Mercadona');
  });
}
