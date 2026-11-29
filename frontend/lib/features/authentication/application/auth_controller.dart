import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../data/auth_repository.dart';
import '../domain/auth_user.dart';

enum AuthStatus { loading, unauthenticated, authenticated }

class AuthController extends ChangeNotifier {
  AuthController(this._repository);

  final AuthRepository _repository;
  AuthStatus status = AuthStatus.loading;
  AuthUser? user;
  String? errorMessage;

  Future<void> restoreSession() async {
    try {
      if (await _repository.readToken() == null) {
        status = AuthStatus.unauthenticated;
      } else {
        user = await _repository.me();
        status = AuthStatus.authenticated;
      }
    } catch (_) {
      try {
        await _repository.logout();
      } catch (_) {
        // Treat an unreadable/expired local session as signed out.
      }
      status = AuthStatus.unauthenticated;
    } finally {
      notifyListeners();
    }
  }

  Future<void> login({required String username, required String password}) async {
    errorMessage = null;
    try {
      final session = await _repository.login(username: username, password: password);
      user = session.user;
      status = AuthStatus.authenticated;
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> registerBoss({required String shopName, required String fullName, required String phone, required String username, required String password, required String confirmPassword, required String registrationCode}) async {
    errorMessage = null;
    try {
      final session = await _repository.registerBoss(shopName: shopName, fullName: fullName, phone: phone, username: username, password: password, confirmPassword: confirmPassword, registrationCode: registrationCode);
      user = session.user;
      status = AuthStatus.authenticated;
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    user = null;
    errorMessage = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
