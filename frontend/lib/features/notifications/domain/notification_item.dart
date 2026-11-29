class NotificationItem {
  const NotificationItem(
      {required this.id,
      required this.type,
      required this.priority,
      required this.title,
      required this.message,
      required this.data,
      required this.createdAt,
      required this.readAt,
      required this.isRead});

  final String id;
  final String type;
  final String priority;
  final String title;
  final String message;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final DateTime? readAt;
  final bool isRead;

  bool get isImportant => priority == 'CRITICAL' || priority == 'IMPORTANT';

  factory NotificationItem.fromJson(Map<String, dynamic> json) =>
      NotificationItem(
        id: json['id'] as String,
        type: json['type'] as String? ?? 'SYSTEM',
        priority: json['priority'] as String? ?? 'NORMAL',
        title: json['title'] as String? ?? '',
        message: json['message'] as String? ?? '',
        data: Map<String, dynamic>.from(json['data'] as Map? ?? const {}),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        readAt: json['readAt'] == null
            ? null
            : DateTime.tryParse(json['readAt'] as String),
        isRead: json['isRead'] as bool? ?? json['readAt'] != null,
      );
}

class NotificationPreference {
  const NotificationPreference(
      {required this.type,
      required this.inAppEnabled,
      required this.pushEnabled});

  final String type;
  final bool inAppEnabled;
  final bool pushEnabled;

  factory NotificationPreference.fromJson(Map<String, dynamic> json) =>
      NotificationPreference(
        type: json['type'] as String,
        inAppEnabled: json['inAppEnabled'] as bool? ?? true,
        pushEnabled: json['pushEnabled'] as bool? ?? true,
      );
}
