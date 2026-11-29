import '../../../core/network/api_client.dart';
import '../domain/daily_price.dart';

class PriceRepository {
  const PriceRepository(this._api);

  final ApiClient _api;

  Stream<Map<String, dynamic>> changes() => _api.sse('/prices/stream');

  Future<List<PriceConfiguration>> list({DateTime? date}) async {
    final query = date == null ? '' : '?date=${_date(date)}';
    final response = await _api.get('/prices$query') as List<dynamic>;
    return response
        .map((item) =>
            PriceConfiguration.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<List<PriceHistoryItem>> history({
    String? productId,
    String? packagingId,
  }) async {
    final query = <String, String>{
      if (productId != null) 'productId': productId,
      if (packagingId != null) 'packagingId': packagingId,
    };
    final suffix = query.isEmpty
        ? ''
        : '?${query.entries.map((entry) => '${entry.key}=${Uri.encodeQueryComponent(entry.value)}').join('&')}';
    final response = await _api.get('/prices/history$suffix') as List<dynamic>;
    return response
        .map((item) =>
            PriceHistoryItem.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<PriceConfiguration> create({
    required PriceConfiguration configuration,
    required DateTime effectiveDate,
    required double purchasePricePerKg,
    required double sellingPricePerKg,
  }) async {
    final response = await _api.post('/prices', {
      'productId': configuration.productId,
      'packagingId': configuration.packagingId,
      'effectiveDate': _date(effectiveDate),
      'purchasePricePerKg': purchasePricePerKg,
      'sellingPricePerKg': sellingPricePerKg,
    });
    return PriceConfiguration.fromJson(
        Map<String, dynamic>.from(response as Map));
  }
}

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
