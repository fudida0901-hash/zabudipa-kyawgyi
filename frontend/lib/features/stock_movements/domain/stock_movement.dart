enum StockMovementType { stockIn, stockOut }

enum StockOutType { sale, internalUse, damagedLost, otherAdjustment }

extension StockOutTypeValues on StockOutType {
  String get apiValue => switch (this) {
        StockOutType.sale => 'SALE',
        StockOutType.internalUse => 'INTERNAL_USE',
        StockOutType.damagedLost => 'DAMAGED_LOST',
        StockOutType.otherAdjustment => 'OTHER_ADJUSTMENT',
      };

  String get label => switch (this) {
        StockOutType.sale => 'ရောင်းချမှု',
        StockOutType.internalUse => 'အတွင်းသုံး',
        StockOutType.damagedLost => 'ပျက်စီး / ပျောက်ဆုံး',
        StockOutType.otherAdjustment => 'အခြားပြင်ဆင်မှု',
      };
}

class StockMovement {
  const StockMovement(
      {required this.id,
      required this.type,
      required this.stockOutType,
      required this.transactionDate,
      required this.product,
      required this.packaging,
      required this.packageCount,
      required this.quantityKg,
      required this.sellingPricePerKg,
      required this.amount,
      required this.note,
      required this.createdBy,
      required this.createdAt});

  final String id;
  final StockMovementType type;
  final StockOutType? stockOutType;
  final DateTime transactionDate;
  final ProductSummary product;
  final PackagingSummary packaging;
  final int packageCount;
  final double quantityKg;
  final double? sellingPricePerKg;
  final double? amount;
  final String? note;
  final String createdBy;
  final DateTime createdAt;

  factory StockMovement.fromJson(Map<String, dynamic> json) => StockMovement(
        id: json['id'] as String,
        type: json['type'] == 'IN'
            ? StockMovementType.stockIn
            : StockMovementType.stockOut,
        stockOutType: _stockOutType(json['stockOutType'] as String?),
        transactionDate: DateTime.parse(json['transactionDate'] as String),
        product: ProductSummary.fromJson(
            Map<String, dynamic>.from(json['product'] as Map)),
        packaging: PackagingSummary.fromJson(
            Map<String, dynamic>.from(json['packaging'] as Map)),
        packageCount: (json['packageCount'] as num).toInt(),
        quantityKg: _number(json['quantityKg']),
        sellingPricePerKg: json['sellingPricePerKg'] == null
            ? null
            : _number(json['sellingPricePerKg']),
        amount: json['amount'] == null ? null : _number(json['amount']),
        note: json['note'] as String?,
        createdBy: (json['createdBy'] as Map)['fullName'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class ProductSummary {
  const ProductSummary(
      {required this.id, required this.name, required this.sku});

  final String id;
  final String name;
  final String sku;

  factory ProductSummary.fromJson(Map<String, dynamic> json) => ProductSummary(
      id: json['id'] as String,
      name: json['name'] as String,
      sku: json['sku'] as String);
}

class PackagingSummary {
  const PackagingSummary({required this.id, required this.weightKg});

  final String id;
  final double weightKg;

  factory PackagingSummary.fromJson(Map<String, dynamic> json) =>
      PackagingSummary(
          id: json['id'] as String, weightKg: _number(json['weightKg']));
}

StockOutType? _stockOutType(String? value) => switch (value) {
      'SALE' => StockOutType.sale,
      'INTERNAL_USE' => StockOutType.internalUse,
      'DAMAGED_LOST' => StockOutType.damagedLost,
      'OTHER_ADJUSTMENT' => StockOutType.otherAdjustment,
      _ => null,
    };

double _number(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
