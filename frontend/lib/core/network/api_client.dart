import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client, FlutterSecureStorage? storage})
      : _client = client ?? http.Client(),
        _storage = storage ?? const FlutterSecureStorage();

  static const tokenKey = 'tea_stock_manager_access_token';
  static const defaultBaseUrl = 'http://localhost:3000/api';

  final http.Client _client;
  final FlutterSecureStorage _storage;

  String get baseUrl => const String.fromEnvironment('API_BASE_URL',
      defaultValue: defaultBaseUrl);

  Future<dynamic> get(String path) => _send('GET', path);

  Future<dynamic> post(String path, Map<String, dynamic> body) =>
      _send('POST', path, body: body);

  Future<dynamic> patch(String path, Map<String, dynamic> body) =>
      _send('PATCH', path, body: body);

  Future<Uint8List> download(String path) async {
    final token = await readToken();
    final headers = <String, String>{'Accept': '*/*'};
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final response =
        await _client.get(Uri.parse('$baseUrl$path'), headers: headers);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      throw ApiException(response.statusCode, _messageFrom(decoded));
    }
    return response.bodyBytes;
  }

  Stream<Map<String, dynamic>> sse(String path) async* {
    final token = await readToken();
    final request = http.Request('GET', Uri.parse('$baseUrl$path'))
      ..headers.addAll({
        'Accept': 'text/event-stream',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      });
    final response = await _client.send(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, 'ဆာဗာနှင့် ချိတ်ဆက်၍ မရပါ');
    }
    await for (final line in response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
      if (!line.startsWith('data:')) continue;
      final data = line.substring(5).trim();
      if (data.isEmpty) continue;
      final decoded = jsonDecode(data);
      if (decoded is Map) yield Map<String, dynamic>.from(decoded);
    }
  }

  Future<String?> readToken() => _storage.read(key: tokenKey);

  Future<void> saveToken(String token) =>
      _storage.write(key: tokenKey, value: token);

  Future<void> clearToken() => _storage.delete(key: tokenKey);

  Future<dynamic> _send(String method, String path,
      {Map<String, dynamic>? body}) async {
    final token = await readToken();
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json'
    };
    if (token != null && token.isNotEmpty)
      headers['Authorization'] = 'Bearer $token';

    final uri = Uri.parse('$baseUrl$path');
    final response = switch (method) {
      'GET' => await _client.get(uri, headers: headers),
      'POST' => await _client.post(uri,
          headers: headers, body: jsonEncode(body ?? <String, dynamic>{})),
      'PATCH' => await _client.patch(uri,
          headers: headers, body: jsonEncode(body ?? <String, dynamic>{})),
      _ => throw StateError('Unsupported HTTP method: $method'),
    };

    final decoded =
        response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, _messageFrom(decoded));
    }
    return decoded;
  }

  String _messageFrom(dynamic decoded) {
    if (decoded is Map && decoded['message'] is List)
      return (decoded['message'] as List).join('\n');
    if (decoded is Map && decoded['message'] is String)
      return decoded['message'] as String;
    return 'ဆာဗာနှင့် ချိတ်ဆက်ရာတွင် ပြဿနာရှိပါသည်။';
  }
}
