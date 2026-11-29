import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../domain/report.dart';

class ReportsRepository {
  const ReportsRepository(this._api);

  final ApiClient _api;

  Future<ReportData> daily(DateTime date) async {
    final response = await _api.get('/reports/daily?date=${_date(date)}');
    return ReportData.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<ReportData> monthly(DateTime month) async {
    final response = await _api.get('/reports/monthly?month=${_month(month)}');
    return ReportData.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<Uint8List> export(
          {required bool monthly,
          required String format,
          required DateTime date}) =>
      _api.download(
          '/reports/export?type=${monthly ? 'monthly' : 'daily'}&format=$format&${monthly ? 'month=${_month(date)}' : 'date=${_date(date)}'}');
}

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
String _month(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}';
