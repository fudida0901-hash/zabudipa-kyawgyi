import '../../../core/network/api_client.dart';
import '../../../core/offline/local_database.dart';
import '../domain/notification_item.dart';

enum NotificationFilter { all, unread, important }

class NotificationsRepository {
  NotificationsRepository(this._api, {LocalDatabase? database})
      : _database = database ?? LocalDatabase();

  final ApiClient _api;
  final LocalDatabase _database;

  Future<List<NotificationItem>> list(NotificationFilter filter) async {
    final value = filter.name;
    final cacheKey = 'notifications:$value';
    try {
      final response =
          await _api.get('/notifications?filter=$value') as List<dynamic>;
      await _database.putCache(cacheKey, response);
      return _map(response);
    } catch (error) {
      if (error is ApiException) rethrow;
      final cached = await _database.getCache(cacheKey);
      if (cached is List) return _map(cached);
      rethrow;
    }
  }

  Future<NotificationItem> markRead(String id) async {
    final response = await _api.post('/notifications/$id/read', {});
    return NotificationItem.fromJson(
        Map<String, dynamic>.from(response as Map));
  }

  Future<void> markAllRead() async {
    await _api.post('/notifications/read-all', {});
  }

  Future<List<NotificationPreference>> preferences() async {
    final response =
        await _api.get('/notifications/preferences') as List<dynamic>;
    return response
        .map((item) => NotificationPreference.fromJson(
            Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<NotificationPreference> updatePreference(String type,
      {bool? inAppEnabled, bool? pushEnabled}) async {
    final response = await _api.patch('/notifications/preferences/$type', {
      if (inAppEnabled != null) 'inAppEnabled': inAppEnabled,
      if (pushEnabled != null) 'pushEnabled': pushEnabled,
    });
    return NotificationPreference.fromJson(
        Map<String, dynamic>.from(response as Map));
  }

  Future<void> registerDevice(
      {required String token, required String platform}) async {
    await _api
        .post('/notifications/devices', {'token': token, 'platform': platform});
  }

  List<NotificationItem> _map(List<dynamic> values) => values
      .map((item) =>
          NotificationItem.fromJson(Map<String, dynamic>.from(item as Map)))
      .toList();
}
