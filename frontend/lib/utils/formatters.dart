import 'package:intl/intl.dart';

const _fullMonths = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];
const _connectors = {'de', 'del', 'la', 'las', 'los', 'el', 'y'};

final _price = NumberFormat.currency(locale: 'es_ES', symbol: '€');
final _date = DateFormat('dd/MM/yyyy');
final _units = NumberFormat('0', 'es_ES');
final _weight = NumberFormat('0.000', 'es_ES');

String formatPrice(double price) => _price.format(price);

String formatDate(DateTime date) => _date.format(date);

/// Three letter month, e.g. `sep`.
String _month(DateTime date) => _fullMonths[date.month - 1].substring(0, 3);

/// Whole quantities without decimals, the rest (weights) with three.
String formatQuantity(double quantity) =>
    (quantity == quantity.roundToDouble() ? _units : _weight).format(quantity);

/// Month and year in full, e.g. `septiembre 2024`.
String formatFullMonth(DateTime date) => '${_fullMonths[date.month - 1]} ${date.year}';

/// Month and year, e.g. `sep 2024`.
String formatMonth(DateTime date) => '${_month(date)} ${date.year}';

/// Month and two-digit year, e.g. `sep 24`.
String formatShortMonth(DateTime date) =>
    '${_month(date)} ${(date.year % 100).toString().padLeft(2, '0')}';

/// Day and month, e.g. `6 dic`.
String formatDayMonth(DateTime date) => '${date.day} ${_month(date)}';

/// Turns an upper case name into title case, keeping Spanish connectors in lower case.
String capitalizeName(String name) {
  final words = name.toLowerCase().split(' ').where((w) => w.isNotEmpty).toList();
  return [
    for (final (i, word) in words.indexed)
      i > 0 && _connectors.contains(word) ? word : word[0].toUpperCase() + word.substring(1),
  ].join(' ');
}

/// Chain and locality, e.g. `Mercadona · Tomares`. Without locality, only the chain.
String storeLabel(String chain, String? locality) {
  final name = capitalizeName(chain);
  final place = capitalizeName(locality ?? '');
  return place.isEmpty ? name : '$name · $place';
}

/// The locality, or the chain when there is none.
String placeLabel(String chain, String? locality) {
  final place = capitalizeName(locality ?? '');
  return place.isEmpty ? capitalizeName(chain) : place;
}
