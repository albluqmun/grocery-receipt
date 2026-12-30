import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/ticket_list.dart';
import '../utils/error_messages.dart';
import '../utils/formatters.dart';
import '../utils/ticket_months.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/content_width.dart';
import '../widgets/link_row.dart';
import '../widgets/row_card.dart';

class TicketListScreen extends ConsumerWidget {
  const TicketListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(ticketListProvider);

    return Scaffold(
      appBar: const AppTopBar(title: 'Tickets'),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyErrorMessage(e))),
        data: (state) {
          if (state.tickets.isEmpty) return const Center(child: Text('No hay tickets.'));
          final months = groupByMonth(state.tickets);
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: months.length + (state.hasMore ? 1 : 0),
            itemBuilder: (context, i) => i < months.length
                ? ContentWidth(child: _Month(month: months[i]))
                // A new key per page, so it asks for the following one.
                : _NextPage(
                    key: ValueKey(state.tickets.length),
                    error: state.nextPageError,
                  ),
          );
        },
      ),
    );
  }
}

class _Month extends StatelessWidget {
  final TicketMonth month;

  const _Month({required this.month});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Semantics(
              header: true,
              child: Text(
                formatFullMonth(month.month),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
          RowCard(
            rows: [
              for (final ticket in month.tickets)
                LinkRow(
                  title: placeLabel(ticket.supermarketName, ticket.supermarketLocality),
                  subtitle: formatDate(ticket.date),
                  trailing: Text(formatPrice(ticket.total)),
                  onTap: () => context.push('/ticket/${ticket.id}'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Last item while there is more. The list builds it shortly before it shows, and
/// that asks for the next page.
class _NextPage extends ConsumerStatefulWidget {
  final Object? error;

  const _NextPage({super.key, required this.error});

  @override
  ConsumerState<_NextPage> createState() => _NextPageState();
}

class _NextPageState extends ConsumerState<_NextPage> {
  @override
  void initState() {
    super.initState();
    // Not after an error: scrolling away and back would retry by itself.
    if (widget.error == null) Future.microtask(_load);
  }

  void _load() {
    if (mounted) ref.read(ticketListProvider.notifier).loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final error = widget.error;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: error == null
            ? const CircularProgressIndicator()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(friendlyErrorMessage(error), textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
                ],
              ),
      ),
    );
  }
}
