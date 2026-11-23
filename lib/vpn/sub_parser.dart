import 'dart:convert';

import 'models.dart';
import 'package:yaml/yaml.dart';

/// Ошибка разбора или загрузки. [code]: empty | dup | unrecognized | http | net | no_servers.
class SubException implements Exception {
  const SubException(this.code, [this.detail = '']);
  final String code;
  final String detail;
  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

const Set<String> _knownSchemes = {
  'vless',
  'vmess',
  'trojan',
  'ss',
  'socks',
  'hysteria2',
  'hy2',
  'tuic',
  'wireguard',
  'anytls',
  'socks5',
  'http',
  'https',
  'ssh',
  'ssr',
  'hysteria',
  'xray',
  'singbox',
};

/// Протоколы, которые умеет встроенное ядро (Xray).
const Set<String> coreSchemes = {
  'vless',
  'vmess',
  'trojan',
  'ss',
  'socks',
  'socks5',
  'xray',
  'singbox',
  'hysteria2',
  'hy2',
  'tuic',
  'anytls',
  'wireguard',
};

String b64decode(String s) {
  var t = s
      .trim()
      .replaceAll('-', '+')
      .replaceAll('_', '/')
      .replaceAll(RegExp(r'\s'), '');
  while (t.length % 4 != 0) {
    t += '=';
  }
  return utf8.decode(base64.decode(t), allowMalformed: true);
}

String _safeDecode(String s) {
  try {
    return Uri.decodeComponent(s);
  } catch (_) {
    return s;
  }
}

bool _isRegional(int r) => r >= 0x1F1E6 && r <= 0x1F1FF;

const Map<String, String> _countries = {
  'финлянд': 'FI',
  'finland': 'FI',
  'нидерланд': 'NL',
  'netherlands': 'NL',
  'голланд': 'NL',
  'герман': 'DE',
  'germany': 'DE',
  'польш': 'PL',
  'poland': 'PL',
  'сша': 'US',
  'usa': 'US',
  'united states': 'US',
  'франц': 'FR',
  'france': 'FR',
  'швеци': 'SE',
  'sweden': 'SE',
  'росси': 'RU',
  'russia': 'RU',
  'турци': 'TR',
  'turkey': 'TR',
  'казахстан': 'KZ',
  'kazakhstan': 'KZ',
  'латви': 'LV',
  'latvia': 'LV',
  'эстони': 'EE',
  'estonia': 'EE',
  'литв': 'LT',
  'lithuania': 'LT',
  'великобритан': 'GB',
  'англи': 'GB',
  'britain': 'GB',
  'kingdom': 'GB',
  'япони': 'JP',
  'japan': 'JP',
  'сингапур': 'SG',
  'singapore': 'SG',
  'гонконг': 'HK',
  'hong kong': 'HK',
  'канад': 'CA',
  'canada': 'CA',
  'армени': 'AM',
  'armenia': 'AM',
  'грузи': 'GE',
  'georgia': 'GE',
  'оаэ': 'AE',
  'emirates': 'AE',
  'швейцар': 'CH',
  'switzerland': 'CH',
  'итали': 'IT',
  'italy': 'IT',
  'испани': 'ES',
  'spain': 'ES',
  'украин': 'UA',
  'ukraine': 'UA',
  'индия': 'IN',
  'india': 'IN',
  'австрал': 'AU',
  'australia': 'AU',
  'норвег': 'NO',
  'norway': 'NO',
  'дани': 'DK',
  'denmark': 'DK',
  'иран': 'IR',
  'iran': 'IR',
  'азербайджан': 'AZ',
  'azerbaijan': 'AZ',
  'китай': 'CN',
  'china': 'CN',
  'бразил': 'BR',
  'brazil': 'BR',
};

/// Выделяет код страны (RU, NL …) из флага-эмодзи в начале имени или из названия страны.
/// Эмодзи в интерфейсе не показываем — флаг рисуется отдельно (FlagIcon). Пустой код — «глобус».
(String, String) _splitFlag(String name) {
  final r = name.runes.toList();
  for (var i = 0; i + 1 < r.length; i++) {
    if (!_isRegional(r[i]) || !_isRegional(r[i + 1])) continue;
    final cc = String.fromCharCodes([
      r[i] - 0x1F1E6 + 65,
      r[i + 1] - 0x1F1E6 + 65,
    ]);
    final rest = String.fromCharCodes([
      ...r.take(i),
      ...r.skip(i + 2),
    ]).trim().replaceFirst(RegExp(r'^[-–—|·:]\s*'), '');
    return (cc, rest);
  }
  final low = name.toLowerCase();
  for (final e in _countries.entries) {
    if (low.contains(e.key)) return (e.value, name);
  }
  return ('', name);
}

/// Разбирает одну ссылку подключения. Возвращает null, если это не ссылка.
ServerNode? parseLink(String raw, {String? name}) {
  final link = raw.trim();
  final i = link.indexOf('://');
  if (i <= 0) return null;
  final scheme = link.substring(0, i).toLowerCase();
  if (!_knownSchemes.contains(scheme)) return null;

  if (scheme == 'xray' || scheme == 'singbox') {
    try {
      final uri = Uri.parse(link);
      final m =
          jsonDecode(b64decode(link.substring(i + 3).split('#').first))
              as Map<String, dynamic>;
      final out = scheme == 'xray'
          ? (m['outbounds'] as List).cast<Map>().firstWhere(
              (o) => !['freedom', 'blackhole', 'dns'].contains(o['protocol']),
            )
          : [
              ...(m['outbounds'] as List? ?? []),
              ...(m['endpoints'] as List? ?? []),
            ].cast<Map>().firstWhere(
              (o) => m['selected'] != null
                  ? o['tag'] == m['selected']
                  : ![
                      'direct',
                      'block',
                      'dns',
                      'selector',
                      'urltest',
                    ].contains(o['type']),
            );
      final kind = '${out['protocol'] ?? out['type']}';
      final settings = out['settings'] as Map? ?? {};
      final dest =
          (settings['vnext'] as List? ?? settings['servers'] as List? ?? [])
              .cast<Map>();
      final peers = out['peers'] as List? ?? [];
      final host =
          '${out['server'] ?? (dest.isEmpty ? (peers.isEmpty ? '' : peers.first['address']) : dest.first['address']) ?? ''}';
      final port =
          int.tryParse(
            '${out['server_port'] ?? (dest.isEmpty ? (peers.isEmpty ? 0 : peers.first['port']) : dest.first['port'])}',
          ) ??
          0;
      final remark = _safeDecode(uri.fragment).trim();
      final title = name ?? remark;
      final (cc, clean) = _splitFlag(
        title.isEmpty ? '${out['tag'] ?? kind.toUpperCase()}' : title,
      );
      if (host.isEmpty || port <= 0) return null;
      return ServerNode(
        id: fnv(link),
        name: clean,
        cc: cc.isNotEmpty ? cc : _splitFlag(remark).$1,
        link: link,
        kind: kind,
        host: host,
        port: port,
        protocol: '${kind.toUpperCase()} / JSON',
        supported: true,
      );
    } catch (_) {
      return null;
    }
  }
  var remark = '';
  var host = '';
  var port = 0;
  var net = 'tcp';
  var sec = 'none';

  try {
    final hash = link.indexOf('#');
    if (hash >= 0) remark = _safeDecode(link.substring(hash + 1));
    final body = hash >= 0 ? link.substring(0, hash) : link;

    if (scheme == 'vmess') {
      final j =
          jsonDecode(b64decode(body.substring(i + 3))) as Map<String, dynamic>;
      if (remark.isEmpty) remark = '${j['ps'] ?? ''}';
      host = '${j['add'] ?? ''}';
      port = int.tryParse('${j['port']}') ?? 0;
      net = '${j['net'] ?? 'tcp'}';
      sec = '${j['tls'] ?? ''}' == 'tls' ? 'tls' : 'none';
    } else {
      var normalized = body;
      if (scheme == 'ss' &&
          !body.substring(i + 3).split('?').first.contains('@')) {
        normalized =
            'ss://${b64decode(body.substring(i + 3).split('?').first)}';
      }
      var uri = Uri.tryParse(normalized);
      final q = uri?.queryParameters ?? const <String, String>{};
      if (scheme == 'ss' && (uri == null || uri.host.isEmpty)) {
        // Старый формат: ss://BASE64(method:pass@host:port)
        final decoded = b64decode(body.substring(i + 3).split('?').first);
        uri = Uri.tryParse('ss://$decoded');
      }
      host = uri?.host ?? '';
      port = uri?.port ?? 0;
      if (port == 0 && ['hysteria2', 'hy2', 'tuic', 'anytls'].contains(scheme))
        port = 443;
      if (port == 0 && ['socks', 'socks5'].contains(scheme)) port = 1080;
      if (port == 0 && scheme == 'wireguard') port = 51820;
      net = q['type'] ?? (scheme == 'trojan' || scheme == 'vless' ? 'tcp' : '');
      sec = q['security'] ?? (scheme == 'trojan' ? 'tls' : 'none');
      if (scheme == 'hysteria2' || scheme == 'hy2' || scheme == 'tuic') {
        net = '';
        sec = '';
      }
    }
  } catch (_) {
    return null;
  }
  if (host.isEmpty || port <= 0 || port > 65535) return null;

  var label = scheme == 'hy2' ? 'HYSTERIA2' : scheme.toUpperCase();
  if (net.isNotEmpty) label += ' / ${net.toUpperCase()}';
  if (sec.isNotEmpty && scheme != 'ss') label += ' / ${sec.toUpperCase()}';

  final shown = (name != null && name.trim().isNotEmpty) ? name.trim() : remark;
  final (cc, cleaned) = _splitFlag(shown);
  var title = cleaned.trim();
  if (title.isEmpty)
    title = host.isEmpty ? scheme.toUpperCase() : '$host:$port';

  return ServerNode(
    id: fnv(link),
    name: title,
    cc: cc.isNotEmpty ? cc : _splitFlag(remark).$1,
    link: link,
    kind: scheme,
    protocol: label,
    host: host,
    port: port,
    supported: coreSchemes.contains(scheme),
  );
}

/// Unwrap import URLs without changing the provider's subscription query.
String normalizeSubscriptionUrl(String raw) {
  var t = raw.trim().replaceAll('\uFEFF', '');
  for (var i = 0; i < 3; i++) {
    final u = Uri.tryParse(t);
    if (u == null) break;
    if (['http', 'https'].contains(u.scheme)) return t;
    final nested = u.queryParameters['url'] ?? u.queryParameters['config'];
    if (nested != null) {
      t = nested;
      continue;
    }
    final match = RegExp(
      r'https?%3[Aa]%2[Ff]%2[Ff].*|https?://.*',
    ).firstMatch(t);
    if (match != null) {
      t = _safeDecode(match.group(0)!);
      continue;
    }
    break;
  }
  return t;
}

String _jsonLink(String scheme, Map data, String name) =>
    '$scheme://${base64Url.encode(utf8.encode(jsonEncode(data))).replaceAll('=', '')}#${Uri.encodeComponent(name)}';

/// Preserve complete Xray profiles; no lossy URI reconstruction for Reality/XHTTP.
List<String> _jsonProfiles(dynamic value) {
  if (value is List) return value.expand(_jsonProfiles).toList();
  if (value is String) return extractLinks(value);
  if (value is! Map) return [];
  final m = Map<String, dynamic>.from(value);
  if (m['endpoints'] is List && m['outbounds'] == null) {
    return [
      for (final e in m['endpoints'] as List)
        _jsonLink('singbox', {
          ...m,
          'selected': e['tag'],
        }, '${e['tag'] ?? 'WireGuard'}'),
    ];
  }
  if (m['outbounds'] is List) {
    final outs = m['outbounds'] as List;
    if (outs.any((o) => o is Map && o['protocol'] != null))
      return [
        _jsonLink(
          'xray',
          m,
          '${m['remarks'] ?? m['remark'] ?? m['name'] ?? 'Профиль Xray'}',
        ),
      ];
    final proxies = outs.whereType<Map>().where(
      (o) => ![
        'direct',
        'block',
        'dns',
        'selector',
        'urltest',
      ].contains(o['type']),
    );
    return [
      for (final o in proxies)
        _jsonLink('singbox', {
          'outbounds': [o],
        }, '${o['tag'] ?? m['name'] ?? 'Профиль sing-box'}'),
    ];
  }
  if (m['protocol'] != null && m['settings'] is Map)
    return [
      _jsonLink('xray', {
        'outbounds': [m],
      }, '${m['tag'] ?? m['name'] ?? 'Xray'}'),
    ];
  if (m['type'] != null && m['server'] != null)
    return [
      _jsonLink('singbox', {
        'outbounds': [_clashToSing(m)],
      }, '${m['name'] ?? m['tag'] ?? m['server']}'),
    ];
  for (final key in [
    'configs',
    'profiles',
    'proxies',
    'servers',
    'nodes',
    'data',
    'items',
    'links',
  ]) {
    if (m[key] != null) {
      final links = _jsonProfiles(m[key]);
      if (links.isNotEmpty) return links;
    }
  }
  return [];
}

Map<String, dynamic> _clashToSing(Map<String, dynamic> node) {
  if (node['server_port'] != null) return node;
  final m = Map<String, dynamic>.from(node);
  if (m['type'] == 'wireguard') {
    final address = <String>[
      if (m['ip'] != null)
        '${m['ip']}${'${m['ip']}'.contains('/') ? '' : '/32'}',
      if (m['ipv6'] != null)
        '${m['ipv6']}${'${m['ipv6']}'.contains('/') ? '' : '/128'}',
    ];
    return {
      'type': 'wireguard',
      'tag': m['name'] ?? 'WireGuard',
      'system': false,
      'address': address,
      'private_key': m['private-key'],
      'peers': [
        {
          'address': m['server'],
          'port': m['port'],
          'public_key': m['public-key'],
          'allowed_ips': ['0.0.0.0/0', '::/0'],
          if (m['pre-shared-key'] != null)
            'pre_shared_key': m['pre-shared-key'],
        },
      ],
    };
  }

  final type = '${m['type']}' == 'ss'
      ? 'shadowsocks'
      : '${m['type']}' == 'socks5'
      ? 'socks'
      : '${m['type']}' == 'hy2'
      ? 'hysteria2'
      : '${m['type']}';
  final out = <String, dynamic>{
    'type': type,
    'tag': '${m['name'] ?? 'proxy'}',
    'server': m['server'],
    'server_port': int.tryParse('${m['port']}') ?? 0,
  };
  for (final k in ['uuid', 'password', 'method', 'flow', 'username']) {
    if (m[k] != null) out[k] = m[k];
  }
  if (type == 'vmess') {
    out['security'] = m['cipher'] ?? 'auto';
    out['alter_id'] = m['alterId'] ?? 0;
  }
  if (m['tls'] == true ||
      ['trojan', 'hysteria2', 'tuic', 'anytls'].contains(type) ||
      m['reality-opts'] != null) {
    final tls = <String, dynamic>{
      'enabled': true,
      'server_name': m['servername'] ?? m['sni'] ?? m['server'],
      'insecure': m['skip-cert-verify'] == true,
    };
    if (m['alpn'] is List) tls['alpn'] = m['alpn'];
    if (m['client-fingerprint'] != null)
      tls['utls'] = {'enabled': true, 'fingerprint': m['client-fingerprint']};
    if (m['reality-opts'] is Map) {
      final opts = m['reality-opts'] as Map;
      tls['reality'] = {
        'enabled': true,
        'public_key': opts['public-key'],
        'short_id': opts['short-id'] ?? '',
      };
    }
    out['tls'] = tls;
  }
  final network = m['network'];
  if (network == 'ws') {
    final opts = m['ws-opts'] as Map? ?? {};
    out['transport'] = {
      'type': 'ws',
      'path': opts['path'] ?? '/',
      'headers': opts['headers'] ?? {},
    };
  }
  if (network == 'grpc') {
    final opts = m['grpc-opts'] as Map? ?? {};
    out['transport'] = {
      'type': 'grpc',
      'service_name': opts['grpc-service-name'] ?? '',
    };
  }
  if (type == 'hysteria2' && m['obfs'] != null)
    out['obfs'] = {'type': m['obfs'], 'password': m['obfs-password'] ?? ''};
  return out;
}

List<String> _wireguardIni(String text) {
  final local = <String, String>{};
  final peers = <Map<String, String>>[];
  Map<String, String>? section;
  for (final raw in text.split(RegExp(r'[\r\n]+'))) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#') || line.startsWith(';')) continue;
    if (line.toLowerCase() == '[interface]') {
      section = local;
      continue;
    }
    if (line.toLowerCase() == '[peer]') {
      section = <String, String>{};
      peers.add(section);
      continue;
    }
    final pos = line.indexOf('=');
    if (pos > 0 && section != null)
      section[line.substring(0, pos).trim().toLowerCase()] = line
          .substring(pos + 1)
          .trim();
  }
  if (local['privatekey'] == null || local['address'] == null || peers.isEmpty)
    return [];
  final endpoint = <String, dynamic>{
    'type': 'wireguard',
    'tag': 'WireGuard',
    'system': false,
    'private_key': local['privatekey'],
    'address': local['address']!.split(',').map((a) => a.trim()).toList(),
    'peers': <Map<String, dynamic>>[],
  };
  if (local['mtu'] != null)
    endpoint['mtu'] = int.tryParse(local['mtu']!) ?? 1408;
  for (final peer in peers) {
    final u = Uri.tryParse('wg://${peer['endpoint'] ?? ''}');
    if (u == null || u.host.isEmpty) return [];
    (endpoint['peers'] as List).add({
      'address': u.host,
      'port': u.port == 0 ? 51820 : u.port,
      'public_key': peer['publickey'],
      'allowed_ips': (peer['allowedips'] ?? '0.0.0.0/0,::/0')
          .split(',')
          .map((a) => a.trim())
          .toList(),
      if (peer['presharedkey'] != null) 'pre_shared_key': peer['presharedkey'],
      if (peer['persistentkeepalive'] != null)
        'persistent_keepalive_interval':
            int.tryParse(peer['persistentkeepalive']!) ?? 0,
    });
  }
  return [
    _jsonLink('singbox', {
      'endpoints': [endpoint],
    }, 'WireGuard'),
  ];
}

/// Lists, nested base64, Xray JSON, sing-box JSON, Clash YAML and mixed URI text.
List<String> extractLinks(String body, [int depth = 0]) {
  if (depth > 3) return [];
  final t = body.trim().replaceAll('\uFEFF', '');
  if (t.isEmpty) return [];
  if (t.toLowerCase().contains('[interface]')) return _wireguardIni(t);
  if (t.startsWith('base64:')) return extractLinks(t.substring(7), depth + 1);
  if (t.startsWith('{') || t.startsWith('[')) {
    try {
      final links = _jsonProfiles(jsonDecode(t));
      if (links.isNotEmpty) return links;
    } catch (_) {}
  }
  if (RegExp(r'(^|\n)\s*proxies\s*:').hasMatch(t)) {
    try {
      final data = jsonDecode(jsonEncode(loadYaml(t)));
      return _jsonProfiles(data);
    } catch (_) {}
  }
  final matches = RegExp(
    r'''(?:vless|vmess|trojan|ss|socks5?|hysteria2|hy2|tuic|wireguard|anytls|ssh|ssr|hysteria|xray|singbox)://[^\s<>\"']+''',
    caseSensitive: false,
  ).allMatches(t);
  final links = [for (final m in matches) m.group(0)!];
  if (links.isNotEmpty) return links;
  try {
    final decoded = b64decode(t);
    if (decoded != t) return extractLinks(decoded, depth + 1);
  } catch (_) {}
  return [];
}

enum InputKind { empty, subscription, config, configs, unknown }

InputKind detectInput(String text) {
  final t = normalizeSubscriptionUrl(text);
  if (t.isEmpty) return InputKind.empty;
  final uri = Uri.tryParse(t);
  if (uri != null &&
      ['http', 'https'].contains(uri.scheme) &&
      uri.host.isNotEmpty &&
      !t.contains('\n'))
    return InputKind.subscription;
  final links = extractLinks(t).where((l) => parseLink(l) != null).length;
  return links == 1
      ? InputKind.config
      : links > 1
      ? InputKind.configs
      : InputKind.unknown;
}

bool isSubscriptionPlaceholder(ServerNode node) =>
    ['0.0.0.0', '::', '127.0.0.1', 'localhost'].contains(node.host) ||
    RegExp(
      r'app.*not.*support|not.*supported|не поддерж|обновите приложение',
      caseSensitive: false,
    ).hasMatch(node.name);
