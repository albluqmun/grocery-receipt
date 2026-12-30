import 'package:dio/dio.dart';

import '../config/api_config.dart';
import '../models/paged_result.dart';
import '../models/price_history_entry.dart';
import '../models/product.dart';
import '../models/ticket.dart';

class ApiService {
  ApiService({HttpClientAdapter? httpClientAdapter})
      : _dio = _buildDio(httpClientAdapter);

  final Dio _dio;

  static Dio _buildDio([HttpClientAdapter? httpClientAdapter]) {
    final dio = Dio(
      BaseOptions(
        baseUrl: '${ApiConfig.baseUrl}${ApiConfig.apiVersion}',
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 10),
        headers: const {'Accept': 'application/json'},
      ),
    );
    if (httpClientAdapter != null) {
      dio.httpClientAdapter = httpClientAdapter;
    }
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (ApiConfig.apiKey.isNotEmpty) {
            options.headers['X-API-Key'] = ApiConfig.apiKey;
          }
          handler.next(options);
        },
      ),
    );
    return dio;
  }

  Future<PagedResult<Product>> searchProducts(
    String query, {
    int limit = 100,
    CancelToken? cancelToken,
  }) async {
    final resp = await _dio.get<Map<String, dynamic>>(
      '/products',
      queryParameters: {'q': query, 'limit': limit},
      cancelToken: cancelToken,
    );
    final data = resp.data;
    if (data == null) throw Exception('Respuesta vacía del servidor.');
    return PagedResult.fromJson(data, Product.fromJson);
  }

  Future<PagedResult<Ticket>> getTickets({int skip = 0, int limit = 50}) async {
    final resp = await _dio.get<Map<String, dynamic>>(
      '/tickets',
      queryParameters: {'skip': skip, 'limit': limit},
    );
    final data = resp.data;
    if (data == null) throw Exception('Respuesta vacía del servidor.');
    return PagedResult.fromJson(data, Ticket.fromJson);
  }

  Future<TicketDetail> getTicket(String id) async {
    final resp = await _dio.get<Map<String, dynamic>>('/tickets/$id');
    final data = resp.data;
    if (data == null) throw Exception('Respuesta vacía del servidor.');
    return TicketDetail.fromJson(data);
  }

  Future<Product> getProduct(String id) async {
    final resp = await _dio.get<Map<String, dynamic>>('/products/$id');
    final data = resp.data;
    if (data == null) throw Exception('Respuesta vacía del servidor.');
    return Product.fromJson(data);
  }

  Future<List<PriceHistoryEntry>> getPriceHistory(String id) async {
    final resp = await _dio.get<List<dynamic>>('/products/$id/prices');
    final data = resp.data;
    if (data == null) throw Exception('Respuesta vacía del servidor.');
    final entries = <PriceHistoryEntry>[];
    for (final raw in data) {
      try {
        entries.add(PriceHistoryEntry.fromJson(raw as Map<String, dynamic>));
      } catch (_) {
        continue;
      }
    }
    return entries;
  }
}
