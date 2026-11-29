import '../../../core/network/api_client.dart';
import '../../../core/offline/local_database.dart';
import '../domain/dashboard_data.dart';

class DashboardRepository {
  DashboardRepository(this._api, {LocalDatabase? database}) : _database = database ?? LocalDatabase();

  final ApiClient _api;
  final LocalDatabase _database;

  Future<DashboardData> fetch() async {
    try {
      final response = await _api.get('/dashboard');
      await _database.putCache('dashboard', response);
      return DashboardData.fromJson(Map<String, dynamic>.from(response as Map));
    } catch (error) {
      if (error is ApiException) rethrow;
      final cached = await _database.getCache('dashboard');
      if (cached is Map) return DashboardData.fromJson(Map<String, dynamic>.from(cached));
      rethrow;
    }
  }
}
