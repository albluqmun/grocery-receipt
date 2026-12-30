import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ticket.dart';
import 'api.dart';

final ticketDetailProvider =
    FutureProvider.autoDispose.family<TicketDetail, String>((ref, id) async {
  final api = ref.watch(apiServiceProvider);
  return api.getTicket(id);
});
