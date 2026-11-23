import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class LocalBridgeException implements Exception {
  const LocalBridgeException(this.code);
  final String code;
  @override
  String toString() => 'Local runtime: $code';
}

class LocalBridge {
  static String? _token;
  static Uri uri(String path) =>
      kIsWeb ? Uri.base.resolve(path) : Uri.parse('http://127.0.0.1:8765$path');
  static Future<Map<String, dynamic>> call(
    String path, [
    Map<String, dynamic>? body,
    bool retry = true,
  ]) async {
    if (_token == null) {
      final r = await http
          .get(uri('/api/local/info'))
          .timeout(const Duration(seconds: 3));
      if (r.statusCode != 200)
        throw StateError('Перезапусти приложение BR Tun.');
      _token = (jsonDecode(r.body) as Map<String, dynamic>)['token'] as String?;
    }
    final headers = {
      'X-BRTun-Token': _token!,
      'Content-Type': 'application/json',
    };
    final r =
        await (body == null
                ? http.get(uri(path), headers: headers)
                : http.post(
                    uri(path),
                    headers: headers,
                    body: jsonEncode(body),
                  ))
            .timeout(const Duration(seconds: 40));
    if (r.statusCode == 403) {
      _token = null;
      if (retry) return call(path, body, false);
    }
    final data = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (r.statusCode != 200)
      throw LocalBridgeException(data['error']?.toString() ?? 'network');
    return data;
  }
}
