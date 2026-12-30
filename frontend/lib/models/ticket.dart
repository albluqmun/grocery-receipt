class Ticket {
  final String id;
  final DateTime date;
  final String supermarketName;
  final String? supermarketLocality;
  final double total;
  final String? driveFileId;

  const Ticket({
    required this.id,
    required this.date,
    required this.supermarketName,
    this.supermarketLocality,
    required this.total,
    this.driveFileId,
  });

  factory Ticket.fromJson(Map<String, dynamic> json) {
    final supermarket = json['supermarket'] as Map<String, dynamic>;
    return Ticket(
      id: json['id'] as String,
      date: DateTime.parse(json['date'] as String),
      supermarketName: supermarket['name'] as String,
      supermarketLocality: supermarket['locality'] as String?,
      total: double.parse(json['total'].toString()),
      driveFileId: json['drive_file_id'] as String?,
    );
  }
}

class TicketLine {
  final String productId;
  final String productName;
  final double quantity;
  final double unitPrice;

  /// What was paid for the line.
  final double lineTotal;

  const TicketLine({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });

  factory TicketLine.fromJson(Map<String, dynamic> json) {
    return TicketLine(
      productId: json['product_id'] as String,
      productName: json['product_name'] as String,
      quantity: double.parse(json['quantity'].toString()),
      unitPrice: double.parse(json['unit_price'].toString()),
      lineTotal: double.parse(json['line_total'].toString()),
    );
  }
}

/// A receipt with its lines, in API order.
class TicketDetail {
  final Ticket ticket;
  final List<TicketLine> lines;

  const TicketDetail({required this.ticket, required this.lines});

  factory TicketDetail.fromJson(Map<String, dynamic> json) {
    return TicketDetail(
      ticket: Ticket.fromJson(json),
      lines: [
        for (final line in json['lines'] as List)
          TicketLine.fromJson(line as Map<String, dynamic>),
      ],
    );
  }
}
