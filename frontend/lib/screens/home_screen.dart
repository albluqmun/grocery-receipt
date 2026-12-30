import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/paged_result.dart';
import '../models/product.dart';
import '../providers/product_search.dart';
import '../theme.dart';
import '../utils/error_messages.dart';
import '../widgets/app_logo.dart';
import '../widgets/content_width.dart';
import '../widgets/debounced_search_field.dart';
import '../widgets/product_tile.dart';
import '../widgets/row_card.dart';

/// Widest the search field and the button get on the cover.
const _coverWidth = 480.0;

/// The cover, with the logo, the search and the way to the receipts. With search text,
/// the header shrinks and the results take the rest of the screen.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// Moves the field between the two layouts with its focus and keyboard.
  final _fieldKey = GlobalKey();
  late final TextEditingController _controller;

  /// Characters of the text, counted up to [minSearchLength]: all the layout depends on.
  /// From the text, not the query, which changes only after the debounce.
  late int _typed;

  int get _typedNow => min(_controller.text.trim().length, minSearchLength);

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(searchQueryProvider))
      ..addListener(_onTextChanged);
    _typed = _typedNow;
  }

  // Only when the layout changes: not on every letter, with its list of results.
  void _onTextChanged() {
    if (_typedNow != _typed) setState(() => _typed = _typedNow);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget get _field => DebouncedSearchField(
        key: _fieldKey,
        controller: _controller,
        onChanged: (text) => ref.read(searchQueryProvider.notifier).state = text.trim(),
      );

  @override
  Widget build(BuildContext context) {
    // The logo of another screen clears the search.
    ref.listen(searchQueryProvider, (_, query) {
      if (query.isEmpty && _controller.text.isNotEmpty) _controller.clear();
    });

    return Scaffold(body: _typed == 0 ? _cover() : _search());
  }

  Widget _cover() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              // Ends halfway down the field.
              const Positioned.fill(bottom: 28, child: ColoredBox(color: AppColors.navy)),
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    const SizedBox(height: 56),
                    const AppLogo(size: 148),
                    const SizedBox(height: 14),
                    Text(
                      'Grocery Receipt',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 28),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: ContentWidth(maxWidth: _coverWidth, child: _field),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ContentWidth(
              maxWidth: _coverWidth,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => context.push('/tickets'),
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Ver tickets'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _search() {
    return Column(
      children: [
        ColoredBox(
          color: AppColors.navy,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
              child: ContentWidth(
                child: Row(
                  children: [
                    HomeLogoButton(size: 44, onPressed: _controller.clear),
                    const SizedBox(width: 4),
                    Expanded(child: _field),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(child: _results()),
      ],
    );
  }

  Widget _results() {
    if (_typed < minSearchLength) {
      return const Center(child: Text('Escribe al menos $minSearchLength caracteres.'));
    }
    const loading = Center(child: CircularProgressIndicator());
    // Still in the debounce: the query is not there yet, so no "Sin resultados." either.
    if (ref.watch(searchQueryProvider).length < minSearchLength) return loading;
    return ref.watch(productSearchProvider).when(
          loading: () => loading,
          error: (e, _) => Center(child: Text(friendlyErrorMessage(e))),
          data: _list,
        );
  }

  Widget _list(PagedResult<Product> page) {
    if (page.items.isEmpty) return const Center(child: Text('Sin resultados.'));
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        ContentWidth(
          child: RowCard(
            rows: [
              for (final product in page.items)
                ProductTile(
                  product: product,
                  onTap: () => context.push('/product/${product.id}'),
                ),
            ],
          ),
        ),
        if (page.total > page.items.length)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Se muestran los ${page.items.length} primeros. Escribe algo más para afinar.',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
