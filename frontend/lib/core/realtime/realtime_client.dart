import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../network/api_client.dart';

class RealtimeEvent {
  const RealtimeEvent(this.name, this.payload);

  final String name;
  final Map<String, dynamic> payload;
}

class RealtimeClient {
  RealtimeClient(this._api);

  final ApiClient _api;
  final _events = StreamController<RealtimeEvent>.broadcast();
  io.Socket? _socket;

  Stream<RealtimeEvent> get events => _events.stream;

  Future<void> connect() async {
    final token = await _api.readToken();
    if (token == null || token.isEmpty || _socket != null) return;
    final apiUri = Uri.parse(_api.baseUrl);
    final basePath = apiUri.path.endsWith('/api')
        ? apiUri.path.substring(0, apiUri.path.length - 4)
        : apiUri.path;
    final socketUri = apiUri.replace(
      path:
          '${basePath.endsWith('/') ? basePath.substring(0, basePath.length - 1) : basePath}/realtime',
      query: '',
      fragment: '',
    );
    final socket = io.io(
      socketUri.toString(),
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .enableReconnection()
          .setReconnectionAttempts(double.infinity)
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(10000)
          .disableAutoConnect()
          .build(),
    );
    _socket = socket;
    for (final name in const [
      'stock.changed',
      'price.changed',
      'notification.created'
    ]) {
      socket.on(name, (data) => _add(name, data));
    }
    socket.onConnect((_) => _add('connected', const <String, dynamic>{}));
    socket.onDisconnect((_) => _add('disconnected', const <String, dynamic>{}));
    socket.onConnectError(
        (error) => _add('connection.error', {'message': '$error'}));
    socket.connect();
  }

  void _add(String name, dynamic data) {
    if (_events.isClosed) return;
    _events.add(RealtimeEvent(
      name,
      data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
    ));
  }

  Future<void> dispose() async {
    _socket?.dispose();
    _socket = null;
    await _events.close();
  }
}
