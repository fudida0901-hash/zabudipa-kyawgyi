class MovementTotals {
  const MovementTotals({required this.packageCount, required this.quantityKg});

  final int packageCount;
  final double quantityKg;

  factory MovementTotals.fromJson(Map<String, dynamic> json) => MovementTotals(
        packageCount: (json['packageCount'] as num?)?.toInt() ?? 0,
        quantityKg: _number(json['quantityKg']),
      );
}

class ReportPackaging {
  const ReportPackaging({
    required this.weightKg,
    required this.currentPackageCount,
    required this.currentStockKg,
    required this.stockInPackages,
    required this.stockInKg,
    required this.stockOutPackages,
    required this.stockOutKg,
    required this.salesRevenue,
  });

  final double weightKg;
  final int currentPackageCount;
  final double currentStockKg;
  final int stockInPackages;
  final double stockInKg;
  final int stockOutPackages;
  final double stockOutKg;
  final double salesRevenue;

  factory ReportPackaging.fromJson(Map<String, dynamic> json) =>
      ReportPackaging(
        weightKg: _number(json['weightKg']),
        currentPackageCount:
            (json['currentPackageCount'] as num?)?.toInt() ?? 0,
        currentStockKg: _number(json['currentStockKg']),
        stockInPackages: (json['stockInPackages'] as num?)?.toInt() ?? 0,
        stockInKg: _number(json['stockInKg']),
        stockOutPackages: (json['stockOutPackages'] as num?)?.toInt() ?? 0,
        stockOutKg: _number(json['stockOutKg']),
        salesRevenue: _number(json['salesRevenue']),
      );
}

class ReportProduct {
  const ReportProduct({
    required this.productName,
    required this.sku,
    required this.currentPackageCount,
    required this.currentStockKg,
    required this.stockInPackages,
    required this.stockInKg,
    required this.stockOutPackages,
    required this.stockOutKg,
    required this.salesRevenue,
    required this.packaging,
  });

  final String productName;
  final String sku;
  final int currentPackageCount;
  final double currentStockKg;
  final int stockInPackages;
  final double stockInKg;
  final int stockOutPackages;
  final double stockOutKg;
  final double salesRevenue;
  final List<ReportPackaging> packaging;

  factory ReportProduct.fromJson(Map<String, dynamic> json) => ReportProduct(
        productName: json['productName'] as String,
        sku: json['sku'] as String,
        currentPackageCount:
            (json['currentPackageCount'] as num?)?.toInt() ?? 0,
        currentStockKg: _number(json['currentStockKg']),
        stockInPackages: (json['stockInPackages'] as num?)?.toInt() ?? 0,
        stockInKg: _number(json['stockInKg']),
        stockOutPackages: (json['stockOutPackages'] as num?)?.toInt() ?? 0,
        stockOutKg: _number(json['stockOutKg']),
        salesRevenue: _number(json['salesRevenue']),
        packaging: (json['packaging'] as List<dynamic>? ?? const [])
            .map((item) => ReportPackaging.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
      );
}

class ReportTransaction {
  const ReportTransaction({
    required this.transactionDate,
    required this.createdAt,
    required this.type,
    required this.stockOutType,
    required this.productName,
    required this.packagingWeightKg,
    required this.packageCount,
    required this.quantityKg,
    required this.amount,
    required this.staffName,
  });

  final DateTime transactionDate;
  final DateTime createdAt;
  final String type;
  final String? stockOutType;
  final String? productName;
  final double? packagingWeightKg;
  final int? packageCount;
  final double? quantityKg;
  final double? amount;
  final String staffName;

  factory ReportTransaction.fromJson(Map<String, dynamic> json) =>
      ReportTransaction(
        transactionDate: DateTime.parse(json['transactionDate'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        type: json['type'] as String,
        stockOutType: json['stockOutType'] as String?,
        productName: json['productName'] as String?,
        packagingWeightKg: json['packagingWeightKg'] == null
            ? null
            : _number(json['packagingWeightKg']),
        packageCount: (json['packageCount'] as num?)?.toInt(),
        quantityKg:
            json['quantityKg'] == null ? null : _number(json['quantityKg']),
        amount: json['amount'] == null ? null : _number(json['amount']),
        staffName: json['staffName'] as String,
      );
}

class ReportPriceHistory {
  const ReportPriceHistory({
    required this.effectiveDate,
    required this.productName,
    required this.packagingWeightKg,
    required this.purchasePricePerKg,
    required this.sellingPricePerKg,
    required this.changedBy,
  });

  final DateTime effectiveDate;
  final String productName;
  final double packagingWeightKg;
  final double purchasePricePerKg;
  final double sellingPricePerKg;
  final String changedBy;

  factory ReportPriceHistory.fromJson(Map<String, dynamic> json) =>
      ReportPriceHistory(
        effectiveDate: DateTime.parse(json['effectiveDate'] as String),
        productName: json['productName'] as String,
        packagingWeightKg: _number(json['packagingWeightKg']),
        purchasePricePerKg: _number(json['purchasePricePerKg']),
        sellingPricePerKg: _number(json['sellingPricePerKg']),
        changedBy: json['changedBy'] as String,
      );
}

class DailySummary {
  const DailySummary(
      {required this.date,
      required this.stockInKg,
      required this.stockOutKg,
      required this.salesRevenue});

  final DateTime date;
  final double stockInKg;
  final double stockOutKg;
  final double salesRevenue;

  factory DailySummary.fromJson(Map<String, dynamic> json) => DailySummary(
        date: DateTime.parse(json['date'] as String),
        stockInKg: _number(json['stockInKg']),
        stockOutKg: _number(json['stockOutKg']),
        salesRevenue: _number(json['salesRevenue']),
      );
}

class ReportData {
  const ReportData({
    required this.period,
    required this.label,
    required this.stockIn,
    required this.stockOut,
    required this.salesRevenue,
    required this.currentInventoryKg,
    required this.currentPackageCount,
    required this.products,
    required this.transactions,
    required this.priceHistory,
    required this.dailySummaries,
  });

  final String period;
  final String label;
  final MovementTotals stockIn;
  final MovementTotals stockOut;
  final double salesRevenue;
  final double currentInventoryKg;
  final int currentPackageCount;
  final List<ReportProduct> products;
  final List<ReportTransaction> transactions;
  final List<ReportPriceHistory> priceHistory;
  final List<DailySummary> dailySummaries;

  bool get isMonthly => period == 'MONTHLY';

  factory ReportData.fromJson(Map<String, dynamic> json) => ReportData(
        period: json['period'] as String,
        label: (json['date'] ?? json['month']) as String,
        stockIn: MovementTotals.fromJson(
            Map<String, dynamic>.from(json['stockIn'] as Map)),
        stockOut: MovementTotals.fromJson(
            Map<String, dynamic>.from(json['stockOut'] as Map)),
        salesRevenue: _number(json['salesRevenue']),
        currentInventoryKg: _number(json['currentInventoryKg']),
        currentPackageCount:
            (json['currentPackageCount'] as num?)?.toInt() ?? 0,
        products: (json['products'] as List<dynamic>? ?? const [])
            .map((item) =>
                ReportProduct.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
        transactions: (json['transactions'] as List<dynamic>? ?? const [])
            .map((item) => ReportTransaction.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
        priceHistory: (json['priceHistory'] as List<dynamic>? ?? const [])
            .map((item) => ReportPriceHistory.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
        dailySummaries: (json['dailySummaries'] as List<dynamic>? ?? const [])
            .map((item) =>
                DailySummary.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
      );
}

double _number(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
