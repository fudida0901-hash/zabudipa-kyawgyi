import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../features/notifications/data/notifications_repository.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase is configured by the host app. Missing native configuration is
    // handled by the foreground app without blocking authentication.
  }
}

class PushNotificationService {
  PushNotificationService(this._repository);

  final NotificationsRepository _repository;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) await _register(token);
      messaging.onTokenRefresh.listen((value) => _register(value));
      _initialized = true;
    } catch (_) {
      // Native Firebase configuration is deployment-specific. The backend
      // remains the source of truth and realtime/in-app notifications work
      // when FCM is not configured yet.
    }
  }

  Future<void> _register(String token) async {
    final platform =
        defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
    try {
      await _repository.registerDevice(token: token, platform: platform);
    } catch (_) {
      // Registration will be retried on the next authenticated app start.
    }
  }
}
