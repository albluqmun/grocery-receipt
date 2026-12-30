/// One page of a list, and how many items there are in all.
class PagedResult<T> {
  final List<T> items;
  final int total;

  const PagedResult({required this.items, required this.total});

  factory PagedResult.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemFromJson,
  ) {
    return PagedResult(
      items: [for (final item in json['items'] as List) itemFromJson(item as Map<String, dynamic>)],
      total: json['total'] as int,
    );
  }
}
