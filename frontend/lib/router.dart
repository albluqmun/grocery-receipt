import 'package:go_router/go_router.dart';

import 'screens/product_screen.dart';
import 'screens/search_screen.dart';
import 'screens/ticket_list_screen.dart';
import 'screens/ticket_screen.dart';

final appRouter = _buildRouter();

GoRouter _buildRouter() {
  // Without it, push does not change the URL.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    routes: [
      GoRoute(path: '/', builder: (ctx, state) => const SearchScreen()),
      GoRoute(path: '/tickets', builder: (ctx, state) => const TicketListScreen()),
      GoRoute(
        path: '/ticket/:id',
        builder: (ctx, state) => TicketScreen(ticketId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/product/:id',
        builder: (ctx, state) => ProductScreen(productId: state.pathParameters['id']!),
      ),
    ],
  );
}
