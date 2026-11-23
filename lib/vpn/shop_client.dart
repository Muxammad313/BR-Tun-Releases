import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'local_bridge.dart';

class ShopException implements Exception {
  const ShopException(this.code);
  final String code;
}

class ShopClient {
  String base = '';
  final _storage = const FlutterSecureStorage();
  bool get _local => kIsWeb || defaultTargetPlatform == TargetPlatform.windows;
  static String newSecret() {
    final r = Random.secure();
    return base64Url
        .encode(List.generate(32, (_) => r.nextInt(256)))
        .replaceAll('=', '');
  }

  Future<String> get _namespace async {
    final hash = await Sha256().hash(utf8.encode(base));
    return 'brtun_shop_${hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
  }

  Future<void> setup([String? address]) async {
    try {
      if (_local) {
        base =
            (await LocalBridge.call('/api/local/service', {
                  if (address != null) 'url': address,
                }))['url']
                as String;
      } else {
        final p = await SharedPreferences.getInstance();
        base =
            address ??
            p.getString('shop_service') ??
            const String.fromEnvironment('SHOP_URL');
        final uri = Uri.tryParse(base);
        if (uri == null ||
            uri.scheme != 'https' ||
            uri.host.isEmpty ||
            uri.userInfo.isNotEmpty ||
            uri.hasQuery ||
            uri.hasFragment) {
          throw const ShopException('service_not_configured');
        }
        base = base.replaceAll(RegExp(r'/+$'), '');
        if (address != null) await p.setString('shop_service', base);
      }
    } on LocalBridgeException catch (e) {
      throw ShopException(e.code);
    } on ShopException {
      rethrow;
    } catch (_) {
      throw const ShopException('service_not_configured');
    }
  }

  Future<String> _secret() async {
    final name = await _namespace;
    try {
      var value = await _storage.read(key: name);
      if (value == null) {
        value = newSecret();
        await _storage.write(key: name, value: value);
      }
      return value;
    } catch (_) {
      throw const ShopException('secure_storage_failed');
    }
  }

  Future<Map<String, dynamic>> call(
    String path, {
    Map<String, dynamic>? body,
    String? idempotency,
  }) async {
    try {
      late int status;
      late Map<String, dynamic> data;
      if (_local) {
        final response = await LocalBridge.call('/api/local/shop', {
          'path': path,
          'method': body == null ? 'GET' : 'POST',
          if (body != null) 'body': body,
          if (idempotency != null) 'idempotency_key': idempotency,
        });
        status = response['status'] as int;
        data = Map<String, dynamic>.from(response['data'] as Map);
      } else {
        final secret = await _secret();
        final request = http.Request(
          body == null ? 'GET' : 'POST',
          Uri.parse('$base$path'),
        )..followRedirects = false;
        request.headers.addAll({
          'Authorization': 'Bearer $secret',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          if (idempotency != null) 'Idempotency-Key': idempotency,
        });
        if (body != null)
          request.body = jsonEncode(
            path == '/api/app/register' ? {'secret': secret} : body,
          );
        final response = await http.Response.fromStream(
          await request.send(),
        ).timeout(const Duration(seconds: 35));
        status = response.statusCode;
        data = Map<String, dynamic>.from(
          jsonDecode(utf8.decode(response.bodyBytes)) as Map,
        );
      }
      if (status < 200 || status >= 300)
        throw ShopException(
          data['error'] as String? ??
              (status == 401 ? 'unauthorized' : 'network'),
        );
      return data;
    } on LocalBridgeException catch (e) {
      throw ShopException(e.code);
    } on ShopException {
      rethrow;
    } catch (_) {
      throw const ShopException('network');
    }
  }

  Future<String> recovery() async => _local
      ? (await LocalBridge.call('/api/local/shop-secret', {
              'action': 'reveal',
            }))['secret']
            as String
      : _secret();
  Future<void> restore(String secret) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(secret))
      throw const ShopException('invalid_recovery');
    if (_local) {
      await LocalBridge.call('/api/local/shop-secret', {
        'action': 'restore',
        'secret': secret,
      });
    } else {
      final request = http.Request('GET', Uri.parse('$base/api/app/me'))
        ..followRedirects = false;
      request.headers['Authorization'] = 'Bearer $secret';
      final response = await request.send().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != 200)
        throw const ShopException('invalid_recovery');
      await response.stream.drain<void>();
      await _storage.write(key: await _namespace, value: secret);
    }
  }
}
