import '../../../core/network/api_client.dart';
import '../../products/data/products_repository.dart';
import '../../products/domain/product.dart';
import '../domain/stock_movement.dart';

class StockMovementsRepository {
  const StockMovementsRepository(this._api);

  final ApiClient _api;

  Future<List<StockMovement>> list({StockMovementType? type}) async {
    final query = type == null
        ? ''
        : '?type=${type == StockMovementType.stockIn ? 'IN' : 'OUT'}';
    final response = await _api.get('/stock-movements$query') as List<dynamic>;
    return response
        .map((item) =>
            StockMovement.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<StockMovement> create(
      {required StockMovementType type,
      required Product product,
      required ProductPackaging packaging,
      required int packageCount,
      required DateTime transactionDate,
      StockOutType? stockOutType,
      String? note,
      required String idempotencyKey}) async {
    return createPayload(payload(
      type: type,
      productId: product.id,
      packagingId: packaging.id,
      packageCount: packageCount,
      transactionDate: transactionDate,
      stockOutType: stockOutType,
      note: note,
      idempotencyKey: idempotencyKey,
    ));
  }

  Future<StockMovement> createPayload(Map<String, dynamic> request) async {
    final response = await _api.post('/stock-movements', request);
    return StockMovement.fromJson(Map<String, dynamic>.from(response as Map));
  }

  static Map<String, dynamic> payload({
      required StockMovementType type,
      required String productId,
      required String packagingId,
      required int packageCount,
      required DateTime transactionDate,
      StockOutType? stockOutType,
      String? note,
      required String idempotencyKey}) => {
      'type': type == StockMovementType.stockIn ? 'IN' : 'OUT',
      'productId': productId,
      'packagingId': packagingId,
      'packageCount': packageCount,
      'transactionDate': _dateOnly(transactionDate),
      if (stockOutType != null) 'stockOutType': stockOutType.apiValue,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      'idempotencyKey': idempotencyKey,
    };

  ProductsRepository productsRepository() => ProductsRepository(_api);
}

String _dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
