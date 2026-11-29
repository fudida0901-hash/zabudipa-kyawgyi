import 'dart:async';

import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/app_shell.dart';
import 'core/widgets/app_state_view.dart';
import 'core/network/api_client.dart';
import 'core/offline/local_database.dart';
import 'core/offline/offline_sync_service.dart';
import 'core/realtime/realtime_client.dart';
import 'core/notifications/push_notification_service.dart';
import 'features/notifications/data/notifications_repository.dart';
import 'features/authentication/application/auth_controller.dart';
import 'features/authentication/data/auth_repository.dart';
import 'features/authentication/presentation/auth_entry_screen.dart';
import 'features/stock_movements/data/stock_movements_repository.dart';

class TeaStockManagerApp extends StatelessWidget {
  const TeaStockManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZABUDIPA KYAWGYI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const AuthGate(),
    );
  }
}

class AuthScope extends InheritedNotifier<AuthController> {
  const AuthScope({required super.notifier, required super.child, super.key});

  static AuthController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuthScope>()!.notifier!;
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final AuthController _controller;
  late final ApiClient _api;
  RealtimeClient? _realtime;
  OfflineSyncCoordinator? _syncCoordinator;

  @override
  void initState() {
    super.initState();
    _api = ApiClient();
    _controller = AuthController(AuthRepository(_api));
    _controller.addListener(_onAuthStateChanged);
    _controller.restoreSession();
  }

  void _onAuthStateChanged() {
    _syncAuthenticatedServices();
    if (mounted) setState(() {});
  }

  void _syncAuthenticatedServices() {
    if (_controller.status == AuthStatus.authenticated && _realtime == null) {
      _realtime = RealtimeClient(_api);
      final offline = OfflineSyncService(
        repository: StockMovementsRepository(_api),
        database: LocalDatabase(),
      );
      _syncCoordinator = OfflineSyncCoordinator(offline);
      unawaited(_realtime!.connect());
      unawaited(_syncCoordinator!.start());
      unawaited(
          PushNotificationService(NotificationsRepository(_api)).initialize());
    } else if (_controller.status != AuthStatus.authenticated &&
        _realtime != null) {
      unawaited(_realtime!.dispose());
      unawaited(_syncCoordinator?.dispose() ?? Future<void>.value());
      _realtime = null;
      _syncCoordinator = null;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onAuthStateChanged);
    _controller.dispose();
    unawaited(_realtime?.dispose() ?? Future<void>.value());
    unawaited(_syncCoordinator?.dispose() ?? Future<void>.value());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      notifier: _controller,
      child: switch (_controller.status) {
        AuthStatus.loading => const Scaffold(body: AppLoadingIndicator()),
        AuthStatus.unauthenticated => const AuthEntryScreen(),
        AuthStatus.authenticated => AppShell(realtime: _realtime!),
      },
    );
  }
}
