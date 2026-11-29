class ProductPackaging {
  const ProductPackaging(
      {required this.id,
      required this.weightKg,
      required this.packageCount,
      required this.stockKg,
      required this.reorderLevelKg,
      required this.isActive,
      required this.sellingPricePerKg});

  final String id;
  final double weightKg;
  final int packageCount;
  final double stockKg;
  final double reorderLevelKg;
  final bool isActive;
  final double? sellingPricePerKg;

  factory ProductPackaging.fromJson(Map<String, dynamic> json) =>
      ProductPackaging(
        id: json['id'] as String,
        weightKg: _number(json['weightKg']),
        packageCount: (json['packageCount'] as num?)?.toInt() ?? 0,
        stockKg: _number(json['stockKg']),
        reorderLevelKg: _number(json['reorderLevelKg']),
        isActive: json['isActive'] as bool? ?? true,
        sellingPricePerKg: json['sellingPricePerKg'] == null
            ? null
            : _number(json['sellingPricePerKg']),
      );
}

class Product {
  const Product(
      {required this.id,
      required this.sku,
      required this.name,
      required this.isActive,
      required this.totalStockKg,
      required this.totalPackageCount,
      required this.reorderLevelKg,
      required this.packaging});

  final String id;
  final String sku;
  final String name;
  final bool isActive;
  final double totalStockKg;
  final int totalPackageCount;
  final double reorderLevelKg;
  final List<ProductPackaging> packaging;

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        id: json['id'] as String,
        sku: json['sku'] as String,
        name: json['name'] as String,
        isActive: json['isActive'] as bool? ?? true,
        totalStockKg: _number(json['totalStockKg']),
        totalPackageCount: (json['totalPackageCount'] as num?)?.toInt() ?? 0,
        reorderLevelKg: _number(json['reorderLevelKg']),
        packaging: (json['packaging'] as List<dynamic>? ?? const [])
            .map((item) => ProductPackaging.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
      );

  Product copyWith({bool? isActive, double? reorderLevelKg}) => Product(
        id: id,
        sku: sku,
        name: name,
        isActive: isActive ?? this.isActive,
        totalStockKg: totalStockKg,
        totalPackageCount: totalPackageCount,
        reorderLevelKg: reorderLevelKg ?? this.reorderLevelKg,
        packaging: packaging,
      );
}

double _number(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
