import 'package:flutter_test/flutter_test.dart';
import 'package:tea_stock_manager/features/stock_movements/data/stock_movements_repository.dart';
import 'package:tea_stock_manager/features/stock_movements/domain/stock_movement.dart';

void main() {
  test('offline payload preserves the server idempotency contract', () {
    final payload = StockMovementsRepository.payload(
      type: StockMovementType.stockOut,
      productId: 'product-950',
      packagingId: 'packaging-5kg',
      packageCount: 4,
      transactionDate: DateTime(2026, 11, 29),
      stockOutType: StockOutType.sale,
      note: 'offline sale',
      idempotencyKey: 'mobile-test-key',
    );

    expect(payload, {
      'type': 'OUT',
      'productId': 'product-950',
      'packagingId': 'packaging-5kg',
      'packageCount': 4,
      'transactionDate': '2026-11-29',
      'stockOutType': 'SALE',
      'note': 'offline sale',
      'idempotencyKey': 'mobile-test-key',
    });
  });
}
