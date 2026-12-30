import '../models/ticket.dart';

/// The receipts of a month.
class TicketMonth {
  /// First day of the month.
  final DateTime month;
  final List<Ticket> tickets;

  const TicketMonth({required this.month, required this.tickets});
}

/// [tickets] must be sorted by date. Their order is kept.
List<TicketMonth> groupByMonth(List<Ticket> tickets) {
  final months = <TicketMonth>[];
  for (final ticket in tickets) {
    final month = DateTime(ticket.date.year, ticket.date.month);
    if (months.isEmpty || months.last.month != month) {
      months.add(TicketMonth(month: month, tickets: []));
    }
    months.last.tickets.add(ticket);
  }
  return months;
}
