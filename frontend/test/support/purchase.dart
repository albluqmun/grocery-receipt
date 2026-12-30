import 'package:grocery_receipt/models/price_history_entry.dart';

/// Builds a history entry. The API returns them newest first; tests must too.
PriceHistoryEntry purchase(
  String date,
  double price, {
  String? locality = 'TOMARES',
  String ticketId = 't1',
}) =>
    PriceHistoryEntry(
      ticketId: ticketId,
      date: DateTime.parse(date),
      supermarketName: 'MERCADONA',
      supermarketLocality: locality,
      unitPrice: price,
    );

/// More than two years with two price rises, newest first.
final sampleHistory = [
  purchase('2026-12-15', 1.15),
  purchase('2026-09-28', 1.15),
  purchase('2025-10-01', 1.05),
  purchase('2024-06-10', 0.95),
];
