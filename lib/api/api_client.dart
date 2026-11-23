import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Ошибка обращения к серверу бота. [code] — "network", "bad_code", "unauthorized", "disabled", "unavailable" и т. п.
class ApiException implements Exception {
  ApiException(this.code, {this.status});
  final String code;
  final int? status;
  bool get unauthorized => status == 401;

  @override
  String toString() => 'ApiException($code, $status)';
}

class Plan {
  Plan({
    required this.id,
    required this.title,
    required this.days,
    required this.price,
    this.oldPrice,
  });
  final String id, title;
  final int days;
  final double price;
  final double? oldPrice;

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
    id: '${j['id']}',
    title: '${j['title']}',
    days: (j['days'] as num?)?.toInt() ?? 0,
    price: (j['price'] as num?)?.toDouble() ?? 0,
    oldPrice: (j['old_price'] as num?)?.toDouble(),
  );
}

class Profile {
  Profile({
    required this.status,
    required this.daysLeft,
    this.expiresAt,
    this.subUrl = '',
    this.buyUrl = '',
    this.supportUrl = '',
    this.plans = const [],
    this.brand = 'BroVPN',
    this.logoUrl,
  });

  /// active | grace | expired | none
  final String status;
  final int daysLeft;
  final DateTime? expiresAt;
  final String subUrl, buyUrl, supportUrl, brand;
  final List<Plan> plans;
  final String? logoUrl;

  bool get active => status == 'active' || status == 'grace';

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    status: '${j['status'] ?? 'none'}',
    daysLeft: (j['days_left'] as num?)?.toInt() ?? 0,
    expiresAt: j['expires_at'] == null
        ? null
        : DateTime.tryParse('${j['expires_at']}'),
    subUrl: '${j['sub_url'] ?? ''}',
    buyUrl: '${j['buy_url'] ?? ''}',
    supportUrl: '${j['support_url'] ?? ''}',
    plans: [
      for (final p in (j['plans'] as List? ?? const []))
        Plan.fromJson(Map<String, dynamic>.from(p as Map)),
    ],
    brand: '${j['brand'] ?? 'BroVPN'}',
    logoUrl: j['logo_url'] as String?,
  );
}

class ServerDto {
  ServerDto({required this.flag, required this.name, required this.link});
  final String flag, name, link;

  factory ServerDto.fromJson(Map<String, dynamic> j) => ServerDto(
    flag: '${j['flag'] ?? ''}',
    name: '${j['name'] ?? 'Сервер'}',
    link: '${j['link'] ?? ''}',
  );
}

/// Клиент API приложения (на стороне бота: /api/app/*).
class ApiClient {
  ApiClient(String baseUrl, {this.token})
    : baseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  final String baseUrl;
  String? token;

  Uri _u(String path, [Map<String, String>? q]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: q);

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
  };

  Future<Map<String, dynamic>> _call(
    Future<http.Response> Function() send,
  ) async {
    http.Response r;
    try {
      r = await send().timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException('network');
    }
    var body = <String, dynamic>{};
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (d is Map) body = Map<String, dynamic>.from(d);
    } catch (_) {}
    if (r.statusCode >= 200 && r.statusCode < 300) return body;
    throw ApiException(
      '${body['error'] ?? 'http_${r.statusCode}'}',
      status: r.statusCode,
    );
  }

  /// Вход по коду из бота (/app). Возвращает токен и профиль.
  Future<(String, Profile)> login(
    String code, {
    required String platform,
    String device = 'BR Tun',
  }) async {
    final j = await _call(
      () => http.post(
        _u('/api/app/login'),
        headers: _headers,
        body: jsonEncode({
          'code': code,
          'platform': platform,
          'device': device,
        }),
      ),
    );
    return ('${j['token']}', Profile.fromJson(j));
  }

  Future<Profile> me() async => Profile.fromJson(
    await _call(() => http.get(_u('/api/app/me'), headers: _headers)),
  );

  Future<List<ServerDto>> servers() async {
    final j = await _call(
      () => http.get(_u('/api/app/servers'), headers: _headers),
    );
    return [
      for (final s in (j['servers'] as List? ?? const []))
        ServerDto.fromJson(Map<String, dynamic>.from(s as Map)),
    ];
  }

  Future<Map<String, dynamic>> version(String platform) => _call(
    () => http.get(
      _u('/api/app/version', {'platform': platform}),
      headers: _headers,
    ),
  );

  Future<void> logout() async {
    await _call(() => http.post(_u('/api/app/logout'), headers: _headers));
  }
}
