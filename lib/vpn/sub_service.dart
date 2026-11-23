import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'local_bridge.dart';

import 'models.dart';
import 'sub_parser.dart';

class SubFetch {
  SubFetch({
    required this.servers,
    this.title,
    this.used = 0,
    this.total = 0,
    this.trafficAvailable = false,
    this.expire,
    this.updateHours,
    this.support = '',
    this.announce = '',
  });
  final List<ServerNode> servers;
  final String? title;
  final int used, total;
  final bool trafficAvailable;
  final DateTime? expire;
  final int? updateHours;
  final String support, announce;
}

String _hv(String v) {
  final t = v.trim();
  if (t.toLowerCase().startsWith('base64:')) {
    try {
      return b64decode(t.substring(7));
    } catch (_) {
      return t;
    }
  }
  try {
    return Uri.decodeComponent(t);
  } catch (_) {
    return t;
  }
}

/// Скачивает подписку по ссылке и разбирает её (серверы, трафик, срок, название).
typedef SubscriptionLoader =
    Future<http.Response> Function(Uri uri, String client);

Future<SubFetch> fetchSubscription(
  String url, {
  SubscriptionLoader? loader,
}) async {
  final uri = Uri.tryParse(normalizeSubscriptionUrl(url));
  if (uri == null ||
      !['http', 'https'].contains(uri.scheme) ||
      uri.host.isEmpty)
    throw const SubException('unrecognized');
  SubException? failure;
  var sendIdentity = false;
  for (final client in [
    'BRTun/0.4',
    'Happ/4.1.1',
    'v2rayNG/1.10.26',
    'Hiddify/2.5.7',
  ]) {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        late http.Response response;
        if (loader != null) {
          response = await loader(uri, client);
        } else if (kIsWeb) {
          final data = await LocalBridge.call('/api/local/subscription', {
            'url': uri.toString(),
            'client': client,
            'send_device_id': sendIdentity,
          });
          response = http.Response.bytes(
            utf8.encode(data['body'] as String),
            200,
            headers: (data['headers'] as Map).map(
              (k, v) => MapEntry(k.toString().toLowerCase(), v.toString()),
            ),
          );
        } else {
          response = await http
              .get(
                uri,
                headers: {
                  'User-Agent': client,
                  'Accept': 'application/json, text/plain, */*',
                  if (sendIdentity) 'X-Hwid': await _installationId(),
                  if (sendIdentity) 'X-Device-OS': defaultTargetPlatform.name,
                },
              )
              .timeout(const Duration(seconds: 20));
        }
        if (response.statusCode != 200)
          throw SubException('http', '${response.statusCode}');
        return parseSubscriptionResponse(response);
      } on SubException catch (e) {
        if (e.code == 'device_limit') rethrow;
        if (e.code == 'hwid_required' && !sendIdentity) {
          sendIdentity = true;
          continue;
        }
        if (e.code == 'hwid_required' && sendIdentity) {
          throw const SubException('device_limit');
        }
        failure = e;
        break;
      } catch (_) {
        throw const SubException('net');
      }
    }
  }
  throw failure ?? const SubException('no_servers');
}

Future<String> _installationId() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('brtunInstallationId');
  if (saved != null) return saved;
  final random = Random.secure();
  final value = List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  await prefs.setString('brtunInstallationId', value);
  return value;
}

SubFetch parseSubscriptionResponse(http.Response res) {
  bool flag(String key) =>
      ['true', '1'].contains(res.headers[key]?.toLowerCase());
  // Providers may set both limit and unsupported when no identity was sent.
  // Negotiate identity first; only an identified refusal proves a full device list.
  if (flag('x-hwid-not-supported')) throw const SubException('hwid_required');
  if (flag('x-hwid-max-devices-reached') || flag('x-hwid-limit'))
    throw const SubException('device_limit');
  final text = utf8.decode(res.bodyBytes, allowMalformed: true);
  final servers = <ServerNode>[];
  final seen = <String>{};
  var rejected = false;
  for (final link in extractLinks(text)) {
    final n = parseLink(link);
    if (n == null) continue;
    if (['0.0.0.0', '::', '127.0.0.1', 'localhost'].contains(n.host) ||
        RegExp(
          r'app.*not.*support|not.*supported|не поддерж|обновите приложение',
          caseSensitive: false,
        ).hasMatch(n.name)) {
      rejected = true;
      continue;
    }
    if (seen.add(n.id)) servers.add(n);
  }
  if (servers.isEmpty) {
    if (rejected ||
        RegExp(
          r'app.*not.*support|unsupported.*client',
          caseSensitive: false,
        ).hasMatch(text))
      throw const SubException('unsupported_client');
    if (text.trimLeft().startsWith('<'))
      throw const SubException('html_subscription');
    throw const SubException('no_servers');
  }
  final h = res.headers;
  var used = 0, total = 0;
  var trafficAvailable = false;
  DateTime? expire;
  final info = h['subscription-userinfo'];
  if (info != null) {
    final m = <String, int>{};
    for (final part in info.split(';')) {
      final kv = part.split('=');
      if (kv.length == 2)
        m[kv[0].trim().toLowerCase()] = int.tryParse(kv[1].trim()) ?? 0;
    }
    trafficAvailable =
        m.containsKey('upload') ||
        m.containsKey('download') ||
        m.containsKey('total');
    used = (m['upload'] ?? 0) + (m['download'] ?? 0);
    total = m['total'] ?? 0;
    final e = m['expire'] ?? 0;
    if (e > 0) expire = DateTime.fromMillisecondsSinceEpoch(e * 1000);
  }

  final title = h['profile-title'] == null ? null : _hv(h['profile-title']!);
  return SubFetch(
    servers: servers,
    trafficAvailable: trafficAvailable,
    title: (title == null || title.trim().isEmpty) ? null : title.trim(),
    used: used,
    total: total,
    expire: expire,
    updateHours: int.tryParse(h['profile-update-interval'] ?? ''),
    support: h['support-url'] ?? '',
    announce: h['announce'] == null ? '' : _hv(h['announce']!),
  );
}
