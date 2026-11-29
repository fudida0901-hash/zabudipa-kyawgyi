import '../../authentication/domain/auth_user.dart';

class StaffMember extends AuthUser {
  const StaffMember(
      {required super.id,
      required super.fullName,
      required super.phone,
      required super.username,
      required super.role,
      required super.isActive,
      super.shopId,
      super.createdAt});

  factory StaffMember.fromJson(Map<String, dynamic> json) {
    final user = AuthUser.fromJson(json);
    return StaffMember(
        id: user.id,
        shopId: user.shopId,
        fullName: user.fullName,
        phone: user.phone,
        username: user.username,
        role: user.role,
        isActive: user.isActive,
        createdAt: user.createdAt);
  }
}

class StaffActivity {
  const StaffActivity(
      {required this.transactionDate,
      required this.createdAt,
      required this.type,
      required this.stockOutType,
      required this.productName,
      required this.packagingWeightKg,
      required this.packageCount,
      required this.quantityKg,
      required this.amount,
      required this.staffName});

  final DateTime transactionDate;
  final DateTime createdAt;
  final String type;
  final String? stockOutType;
  final String productName;
  final double? packagingWeightKg;
  final int packageCount;
  final double quantityKg;
  final double? amount;
  final String staffName;

  factory StaffActivity.fromJson(Map<String, dynamic> json) => StaffActivity(
        transactionDate: DateTime.parse(json['transactionDate'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        type: json['type'] as String,
        stockOutType: json['stockOutType'] as String?,
        productName: json['productName'] as String,
        packagingWeightKg: json['packagingWeightKg'] == null
            ? null
            : _number(json['packagingWeightKg']),
        packageCount: (json['packageCount'] as num?)?.toInt() ?? 0,
        quantityKg: _number(json['quantityKg']),
        amount: json['amount'] == null ? null : _number(json['amount']),
        staffName: json['staffName'] as String,
      );
}

double _number(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
