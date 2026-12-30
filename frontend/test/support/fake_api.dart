import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_receipt/models/paged_result.dart';
import 'package:grocery_receipt/models/price_history_entry.dart';
import 'package:grocery_receipt/models/product.dart';
import 'package:grocery_receipt/models/ticket.dart';
import 'package:grocery_receipt/services/api_service.dart';

Ticket ticket(
  String id,
  String date, {
  double total = 23.17,
  String? locality = 'TOMARES',
  String? driveFileId = 'drive-1',
}) =>
    Ticket(
      id: id,
      date: DateTime.parse(date),
      supermarketName: 'MERCADONA',
      supermarketLocality: locality,
      total: total,
      driveFileId: driveFileId,
    );

TicketLine line(String productId, String name, double quantity, double unitPrice, double total) =>
    TicketLine(
      productId: productId,
      productName: name,
      quantity: quantity,
      unitPrice: unitPrice,
      lineTotal: total,
    );

/// In-memory API. Every product and receipt id exists and has the same content.
class FakeApi extends Fake implements ApiService {
  FakeApi({
    this.tickets = const [],
    this.lines = const [],
    this.history = const [],
    this.products = const [],
    this.productTotal,
  });

  List<Ticket> tickets;
  List<TicketLine> lines;
  List<PriceHistoryEntry> history;
  List<Product> products;

  /// Matches in the server, when they are more than [products].
  int? productTotal;

  /// Thrown by the next calls while it is set.
  Object? error;

  /// Every search text and every `skip` asked for, in order.
  final searches = <String>[];
  final skips = <int>[];

  @override
  Future<PagedResult<Product>> searchProducts(
    String query, {
    int limit = 100,
    CancelToken? cancelToken,
  }) async {
    searches.add(query);
    if (error != null) throw error!;
    return PagedResult(items: products, total: productTotal ?? products.length);
  }

  @override
  Future<PagedResult<Ticket>> getTickets({int skip = 0, int limit = 50}) async {
    skips.add(skip);
    if (error != null) throw error!;
    return PagedResult(
      items: tickets.skip(skip).take(limit).toList(),
      total: tickets.length,
    );
  }

  @override
  Future<TicketDetail> getTicket(String id) async {
    if (error != null) throw error!;
    return TicketDetail(
      ticket: tickets.firstWhere((t) => t.id == id, orElse: () => ticket(id, '2026-12-15')),
      lines: lines,
    );
  }

  @override
  Future<Product> getProduct(String id) async {
    if (error != null) throw error!;
    return Product(id: id, name: 'LECHE ENTERA');
  }

  @override
  Future<List<PriceHistoryEntry>> getPriceHistory(String id) async => history;
}
