import '../../../core/network/api_client.dart';
import '../domain/auth_user.dart';

class AuthSession {
  const AuthSession({required this.accessToken, required this.user});

  final String accessToken;
  final AuthUser user;

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(accessToken: json['accessToken'] as String, user: AuthUser.fromJson(Map<String, dynamic>.from(json['user'] as Map)));
}

class AuthRepository {
  const AuthRepository(this._api);

  final ApiClient _api;

  Future<String?> readToken() => _api.readToken();

  Future<AuthSession> login({required String username, required String password}) async {
    final response = Map<String, dynamic>.from(await _api.post('/auth/login', {'username': username, 'password': password}) as Map);
    final session = AuthSession.fromJson(response);
    await _api.saveToken(session.accessToken);
    return session;
  }

  Future<AuthSession> registerBoss({required String shopName, required String fullName, required String phone, required String username, required String password, required String confirmPassword, required String registrationCode}) async {
    final response = Map<String, dynamic>.from(await _api.post('/auth/register/boss', {
      'shopName': shopName,
      'fullName': fullName,
      'phone': phone,
      'username': username,
      'password': password,
      'confirmPassword': confirmPassword,
      'registrationCode': registrationCode,
    }) as Map);
    final session = AuthSession.fromJson(response);
    await _api.saveToken(session.accessToken);
    return session;
  }

  Future<AuthUser> me() async => AuthUser.fromJson(Map<String, dynamic>.from(await _api.get('/auth/me') as Map));

  Future<void> logout() => _api.clearToken();
}
