import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/link.dart';

import '../models/ticket.dart';
import '../providers/ticket_detail.dart';
import '../utils/error_messages.dart';
import '../utils/formatters.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/content_width.dart';
import '../widgets/link_row.dart';
import '../widgets/row_card.dart';

class TicketScreen extends ConsumerWidget {
  final String ticketId;
  const TicketScreen({super.key, required this.ticketId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(ticketDetailProvider(ticketId));

    return Scaffold(
      appBar: const AppTopBar(title: 'Ticket'),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(friendlyErrorMessage(e, notFound: 'No se ha encontrado el ticket.')),
        ),
        data: (d) => SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TicketHeader(ticket: d.ticket),
                const SizedBox(height: 12),
                RowCard(
                  title: 'Productos',
                  count: d.lines.length,
                  rows: [
                    for (final line in d.lines)
                      LinkRow(
                        title: line.productName,
                        subtitle: line.quantity == 1
                            ? null
                            : '${formatQuantity(line.quantity)} × ${formatPrice(line.unitPrice)}',
                        trailing: Text(formatPrice(line.lineTotal)),
                        onTap: () => context.push('/product/${line.productId}'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Store, date, total and the way to the PDF.
class _TicketHeader extends StatelessWidget {
  final Ticket ticket;

  const _TicketHeader({required this.ticket});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final driveFileId = ticket.driveFileId;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              storeLabel(ticket.supermarketName, ticket.supermarketLocality),
              style: textTheme.titleMedium,
            ),
            Text(formatDate(ticket.date), style: textTheme.bodySmall),
            Text(
              formatPrice(ticket.total),
              style: textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (driveFileId != null) ...[
              const SizedBox(height: 12),
              // A real link and not launchUrl: the browser does not block it.
              Link(
                uri: Uri.https('drive.google.com', '/file/d/$driveFileId/view'),
                target: LinkTarget.blank,
                builder: (context, followLink) => OutlinedButton.icon(
                  onPressed: followLink,
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Ver PDF'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
