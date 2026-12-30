import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/paged_result.dart';
import '../models/product.dart';
import 'api.dart';

/// Shorter texts are not searched.
const minSearchLength = 3;

final searchQueryProvider = StateProvider<String>((ref) => '');

final productSearchProvider =
    FutureProvider.autoDispose<PagedResult<Product>>((ref) async {
  final q = ref.watch(searchQueryProvider);
  if (q.length < minSearchLength) return const PagedResult(items: [], total: 0);
  final api = ref.watch(apiServiceProvider);
  final cancelToken = CancelToken();
  ref.onDispose(() => cancelToken.cancel());
  return api.searchProducts(q, cancelToken: cancelToken);
});
