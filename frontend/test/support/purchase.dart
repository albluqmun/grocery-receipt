import 'package:grocery_receipt/models/price_history_entry.dart';

/// Builds a history entry. The API returns them newest first; tests must too.
PriceHistoryEntry purchase(String date, double price, {String? locality = 'TOMARES'}) =>
    PriceHistoryEntry(
      date: DateTime.parse(date),
      supermarketName: 'MERCADONA',
      supermarketLocality: locality,
      unitPrice: price,
    );
