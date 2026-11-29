import '../../../core/network/api_client.dart';
import '../../../core/offline/local_database.dart';
import '../domain/product.dart';

class ProductsRepository {
  ProductsRepository(this._api, {LocalDatabase? database})
      : _database = database ?? LocalDatabase();

  final ApiClient _api;
  final LocalDatabase _database;

  Future<List<Product>> list({String? search, DateTime? date}) async {
    final params = <String, String>{
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (date != null) 'date': _dateOnly(date),
    };
    final query = params.isEmpty
        ? ''
        : '?${params.entries.map((entry) => '${entry.key}=${Uri.encodeQueryComponent(entry.value)}').join('&')}';
    final cacheKey =
        'products:${search?.trim() ?? ''}:${date == null ? '' : _dateOnly(date)}';
    try {
      final response = await _api.get('/products$query') as List<dynamic>;
      await _database.putCache(cacheKey, response);
      return response
          .map((item) =>
              Product.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    } catch (error) {
      if (error is ApiException) rethrow;
      final cached = await _database.getCache(cacheKey);
      if (cached is List) {
        return cached
            .map((item) =>
                Product.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();
      }
      rethrow;
    }
  }

  Future<Product> updateProduct(Product product,
      {required bool isActive, required double reorderLevelKg}) async {
    final response = await _api.patch('/products/${product.id}',
        {'isActive': isActive, 'reorderLevelKg': reorderLevelKg});
    return Product.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<Product> updatePackaging(Product product,
      {required String packagingId,
      required int packageCount,
      required double reorderLevelKg}) async {
    final response =
        await _api.patch('/products/${product.id}/packaging/$packagingId', {
      'packageCount': packageCount,
      'reorderLevelKg': reorderLevelKg,
    });
    return Product.fromJson(Map<String, dynamic>.from(response as Map));
  }
}

String _dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
