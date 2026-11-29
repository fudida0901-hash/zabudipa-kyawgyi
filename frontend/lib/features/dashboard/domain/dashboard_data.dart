class DashboardData {
  const DashboardData({required this.role, required this.quickActions, required this.summary, required this.lowStockAlerts, required this.notifications, this.recentTransactions = const [], this.recentActivities = const []});

  final String role;
  final List<String> quickActions;
  final DashboardSummary summary;
  final List<DashboardTransaction> recentTransactions;
  final List<DashboardTransaction> recentActivities;
  final List<LowStockAlert> lowStockAlerts;
  final List<DashboardNotification> notifications;

  bool get isBoss => role == 'BOSS';

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    final summary = Map<String, dynamic>.from(json['summary'] as Map? ?? <String, dynamic>{});
    final quickActions = (json['quickActions'] as List? ?? const []).map((item) => item.toString()).toList(growable: false);
    return DashboardData(
      role: json['role'] as String? ?? 'STAFF',
      quickActions: quickActions,
      summary: DashboardSummary.fromJson(summary),
      recentTransactions: _mapList(json['recentTransactions']),
      recentActivities: _mapList(json['recentActivities']),
      lowStockAlerts: (json['lowStockAlerts'] as List? ?? const []).map((item) => LowStockAlert.fromJson(Map<String, dynamic>.from(item as Map))).toList(growable: false),
      notifications: (json['notifications'] as List? ?? const []).map((item) => DashboardNotification.fromJson(Map<String, dynamic>.from(item as Map))).toList(growable: false),
    );
  }

  static List<DashboardTransaction> _mapList(dynamic value) => (value as List? ?? const []).map((item) => DashboardTransaction.fromJson(Map<String, dynamic>.from(item as Map))).toList(growable: false);
}

class DashboardSummary {
  const DashboardSummary({required this.currentInventoryKg, required this.packageCount, this.stockReceivedKg, this.stockIssuedKg, this.salesRevenue});

  final double currentInventoryKg;
  final int packageCount;
  final double? stockReceivedKg;
  final double? stockIssuedKg;
  final double? salesRevenue;

  factory DashboardSummary.fromJson(Map<String, dynamic> json) => DashboardSummary(
        currentInventoryKg: _double(json['currentInventoryKg']),
        packageCount: _double(json['packageCount']).round(),
        stockReceivedKg: json.containsKey('stockReceivedKg') ? _double(json['stockReceivedKg']) : null,
        stockIssuedKg: json.containsKey('stockIssuedKg') ? _double(json['stockIssuedKg']) : null,
        salesRevenue: json.containsKey('salesRevenue') ? _double(json['salesRevenue']) : null,
      );
}

class DashboardTransaction {
  const DashboardTransaction({required this.id, required this.type, required this.productName, required this.quantityKg, required this.amount, required this.actorName, required this.createdAt, this.packagingWeightKg, this.packageCount, this.stockOutType, this.transactionDate});

  final String id;
  final String type;
  final String? productName;
  final double? quantityKg;
  final double? packagingWeightKg;
  final int? packageCount;
  final String? stockOutType;
  final DateTime? transactionDate;
  final double? amount;
  final String actorName;
  final DateTime createdAt;

  factory DashboardTransaction.fromJson(Map<String, dynamic> json) => DashboardTransaction(
        id: json['id'] as String,
        type: json['type'] as String,
        productName: json['productName'] as String?,
        quantityKg: json['quantityKg'] == null ? null : _double(json['quantityKg']),
        packagingWeightKg: json['packagingWeightKg'] == null ? null : _double(json['packagingWeightKg']),
        packageCount: (json['packageCount'] as num?)?.toInt(),
        stockOutType: json['stockOutType'] as String?,
        transactionDate: json['transactionDate'] == null ? null : DateTime.tryParse(json['transactionDate'] as String),
        amount: json['amount'] == null ? null : _double(json['amount']),
        actorName: json['actorName'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      );
}

class LowStockAlert {
  const LowStockAlert({required this.productId, required this.productName, required this.currentStockKg, required this.reorderLevelKg});

  final String productId;
  final String productName;
  final double currentStockKg;
  final double reorderLevelKg;

  factory LowStockAlert.fromJson(Map<String, dynamic> json) => LowStockAlert(productId: json['productId'] as String, productName: json['productName'] as String, currentStockKg: _double(json['currentStockKg']), reorderLevelKg: _double(json['reorderLevelKg']));
}

class DashboardNotification {
  const DashboardNotification({required this.id, required this.type, required this.title, required this.message});

  final String id;
  final String type;
  final String title;
  final String message;

  factory DashboardNotification.fromJson(Map<String, dynamic> json) => DashboardNotification(id: json['id'] as String, type: json['type'] as String, title: json['title'] as String, message: json['message'] as String);
}

double _double(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
