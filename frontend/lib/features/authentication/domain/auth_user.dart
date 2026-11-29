class AuthUser {
  const AuthUser({required this.id, required this.fullName, required this.phone, required this.username, required this.role, required this.isActive, this.shopId, this.createdAt});

  final String id;
  final String? shopId;
  final String fullName;
  final String phone;
  final String username;
  final String role;
  final bool isActive;
  final DateTime? createdAt;

  bool get isBoss => role == 'BOSS';

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        shopId: json['shopId'] as String?,
        fullName: json['fullName'] as String,
        phone: json['phone'] as String,
        username: json['username'] as String,
        role: json['role'] as String,
        isActive: json['isActive'] as bool? ?? true,
        createdAt: json['createdAt'] == null ? null : DateTime.tryParse(json['createdAt'] as String),
      );
}
