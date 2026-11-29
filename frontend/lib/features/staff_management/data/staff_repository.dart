import '../../../core/network/api_client.dart';
import '../domain/staff_member.dart';

class StaffRepository {
  const StaffRepository(this._api);

  final ApiClient _api;

  Future<List<StaffMember>> list() async {
    final response = await _api.get('/staff');
    if (response is List)
      return response
          .map((item) =>
              StaffMember.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    return [StaffMember.fromJson(Map<String, dynamic>.from(response as Map))];
  }

  Future<StaffMember> create(
      {required String fullName,
      required String phone,
      required String username,
      required String password,
      required String confirmPassword}) async {
    final response = Map<String, dynamic>.from(await _api.post('/staff', {
      'fullName': fullName,
      'phone': phone,
      'username': username,
      'password': password,
      'confirmPassword': confirmPassword
    }) as Map);
    return StaffMember.fromJson(response);
  }

  Future<StaffMember> updateStatus(
          {required String id, required bool isActive}) async =>
      StaffMember.fromJson(Map<String, dynamic>.from(await _api
          .patch('/staff/$id/status', {'isActive': isActive}) as Map));

  Future<StaffMember> update(
          {required String id,
          required String fullName,
          required String phone}) async =>
      StaffMember.fromJson(Map<String, dynamic>.from(await _api
          .patch('/staff/$id', {'fullName': fullName, 'phone': phone}) as Map));

  Future<List<StaffActivity>> activity(String id) async {
    final response = await _api.get('/staff/$id/activity') as List<dynamic>;
    return response
        .map((item) =>
            StaffActivity.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }
}
