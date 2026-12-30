import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ticket.dart';
import 'api.dart';

const _pageSize = 50;

/// The receipts loaded so far, newest first.
class TicketListState {
  final List<Ticket> tickets;
  final bool hasMore;

  /// Why the last page failed, if it did.
  final Object? nextPageError;

  const TicketListState({required this.tickets, required this.hasMore, this.nextPageError});
}

class TicketListNotifier extends AutoDisposeAsyncNotifier<TicketListState> {
  /// Rows asked for. Not the number of receipts: one added meanwhile pushes the rest down,
  /// the last one comes again and is dropped, and the end would never be reached.
  var _skip = 0;
  var _loading = false;
  var _disposed = false;

  @override
  Future<TicketListState> build() async {
    _loading = false;
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    final page = await ref.watch(apiServiceProvider).getTickets(limit: _pageSize);
    _skip = _pageSize;
    return TicketListState(tickets: page.items, hasMore: _skip < page.total);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (_loading || current == null || !current.hasMore) return;
    _loading = true;
    // Clears the error of a previous attempt, so the spinner shows.
    state = AsyncData(TicketListState(tickets: current.tickets, hasMore: true));
    try {
      final page = await ref.read(apiServiceProvider).getTickets(skip: _skip, limit: _pageSize);
      if (_disposed) return;
      _skip += _pageSize;
      final known = {for (final ticket in current.tickets) ticket.id};
      state = AsyncData(TicketListState(
        tickets: [...current.tickets, ...page.items.where((t) => !known.contains(t.id))],
        hasMore: page.items.isNotEmpty && _skip < page.total,
      ));
    } catch (e) {
      if (_disposed) return;
      state = AsyncData(
        TicketListState(tickets: current.tickets, hasMore: true, nextPageError: e),
      );
    } finally {
      _loading = false;
    }
  }
}

final ticketListProvider =
    AsyncNotifierProvider.autoDispose<TicketListNotifier, TicketListState>(TicketListNotifier.new);
