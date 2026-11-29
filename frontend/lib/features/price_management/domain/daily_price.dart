class PriceSnapshot {
  const PriceSnapshot({
    required this.id,
    required this.effectiveDate,
    required this.purchasePricePerKg,
    required this.sellingPricePerKg,
    required this.changedBy,
    required this.createdAt,
  });

  final String id;
  final DateTime effectiveDate;
  final double purchasePricePerKg;
  final double sellingPricePerKg;
  final String changedBy;
  final DateTime createdAt;

  factory PriceSnapshot.fromJson(Map<String, dynamic> json) => PriceSnapshot(
        id: json['id'] as String,
        effectiveDate: DateTime.parse(json['effectiveDate'] as String),
        purchasePricePerKg: _number(json['purchasePricePerKg']),
        sellingPricePerKg: _number(json['sellingPricePerKg']),
        changedBy: (json['changedBy'] as Map?)?['fullName']?.toString() ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class PriceConfiguration {
  const PriceConfiguration({
    required this.productId,
    required this.productName,
    required this.sku,
    required this.packagingId,
    required this.weightKg,
    required this.current,
    required this.previous,
    required this.sellingPriceMovement,
  });

  final String productId;
  final String productName;
  final String sku;
  final String packagingId;
  final double weightKg;
  final PriceSnapshot? current;
  final PriceSnapshot? previous;
  final double? sellingPriceMovement;

  factory PriceConfiguration.fromJson(Map<String, dynamic> json) {
    final product = Map<String, dynamic>.from(json['product'] as Map);
    final packaging = Map<String, dynamic>.from(json['packaging'] as Map);
    final currentJson = json['current'];
    final previousJson = json['previous'];
    return PriceConfiguration(
      productId: product['id'] as String,
      productName: product['name'] as String,
      sku: product['sku'] as String,
      packagingId: packaging['id'] as String,
      weightKg: _number(packaging['weightKg']),
      current: currentJson == null
          ? null
          : PriceSnapshot.fromJson(
              Map<String, dynamic>.from(currentJson as Map)),
      previous: previousJson == null
          ? null
          : PriceSnapshot.fromJson(
              Map<String, dynamic>.from(previousJson as Map)),
      sellingPriceMovement: json['sellingPriceMovement'] == null
          ? null
          : _number(json['sellingPriceMovement']),
    );
  }
}

class PriceHistoryItem extends PriceSnapshot {
  const PriceHistoryItem({
    required super.id,
    required super.effectiveDate,
    required super.purchasePricePerKg,
    required super.sellingPricePerKg,
    required super.changedBy,
    required super.createdAt,
    required this.productName,
    required this.packagingWeightKg,
  });

  final String productName;
  final double packagingWeightKg;

  factory PriceHistoryItem.fromJson(Map<String, dynamic> json) {
    final snapshot = PriceSnapshot.fromJson(json);
    final product = Map<String, dynamic>.from(json['product'] as Map);
    final packaging = Map<String, dynamic>.from(json['packaging'] as Map);
    return PriceHistoryItem(
      id: snapshot.id,
      effectiveDate: snapshot.effectiveDate,
      purchasePricePerKg: snapshot.purchasePricePerKg,
      sellingPricePerKg: snapshot.sellingPricePerKg,
      changedBy: snapshot.changedBy,
      createdAt: snapshot.createdAt,
      productName: product['name'] as String,
      packagingWeightKg: _number(packaging['weightKg']),
    );
  }
}

double _number(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
