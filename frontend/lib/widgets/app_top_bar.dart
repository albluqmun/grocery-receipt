import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/product_search.dart';
import 'app_logo.dart';

/// Navy bar of every screen but home: back, title and the logo, which goes home.
class AppTopBar extends ConsumerWidget implements PreferredSizeWidget {
  final String title;

  const AppTopBar({super.key, required this.title});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppBar(
      // Not the automatic arrow: it hides when there is nothing to go back to.
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Atrás',
        onPressed: () => context.canPop() ? context.pop() : context.go('/'),
      ),
      title: Text(title),
      actions: [
        IconButton(
          tooltip: 'Ir a la portada',
          onPressed: () {
            ref.read(searchQueryProvider.notifier).state = '';
            context.go('/');
          },
          icon: const AppLogo(size: 36),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}
