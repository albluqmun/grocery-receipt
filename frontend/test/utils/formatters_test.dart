import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/utils/formatters.dart';

void main() {
  test('formats prices and dates in Spanish', () {
    expect(formatPrice(2.6), '2,60\u00A0€');
    expect(formatDate(DateTime(2026, 1, 5)), '05/01/2026');
    expect(formatMonth(DateTime(2024, 9, 1)), 'sep 2024');
    expect(formatShortMonth(DateTime(2024, 9, 1)), 'sep 24');
    expect(formatFullMonth(DateTime(2024, 9, 1)), 'septiembre 2024');
  });

  test('capitalizes names, keeping Spanish connectors in lower case', () {
    expect(capitalizeName('MERCADONA'), 'Mercadona');
    expect(capitalizeName('JEREZ DE LA FRONTERA'), 'Jerez de la Frontera');
    expect(capitalizeName('LA RINCONADA'), 'La Rinconada');
    expect(capitalizeName('ÉCIJA'), 'Écija');
    expect(capitalizeName('  VILLA  NUEVA '), 'Villa Nueva');
    expect(capitalizeName(''), '');
  });

  test('formats whole quantities without decimals and weights with three', () {
    expect(formatQuantity(6), '6');
    expect(formatQuantity(0.41), '0,410');
    expect(formatQuantity(1.005), '1,005');
    expect(formatQuantity(1200), '1200');
  });

  test('store label omits a missing locality', () {
    expect(storeLabel('MERCADONA', 'TOMARES'), 'Mercadona · Tomares');
    expect(storeLabel('MERCADONA', null), 'Mercadona');
    expect(storeLabel('MERCADONA', ' '), 'Mercadona');
  });

  test('place label is the locality, or the chain without one', () {
    expect(placeLabel('MERCADONA', 'JEREZ DE LA FRONTERA'), 'Jerez de la Frontera');
    expect(placeLabel('MERCADONA', null), 'Mercadona');
    expect(placeLabel('MERCADONA', ' '), 'Mercadona');
  });
}
