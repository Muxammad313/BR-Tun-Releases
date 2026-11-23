import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:brovpn/vpn/sub_parser.dart';
import 'package:brovpn/vpn/sub_service.dart';

void main() {
  const a =
      'vless://00000000-0000-4000-8000-000000000001@one.example.com:443?security=reality&pbk=abc#Finland';
  const b = 'trojan://password@two.example.com:443?sni=two.example.com#Germany';
  test('a saved display name keeps the flag from its original link', () {
    final link = a.replaceFirst(
      'Finland',
      Uri.encodeComponent('🇿🇦 Server 1'),
    );
    final fresh = parseLink(link)!;
    final restored = parseLink(link, name: fresh.name)!;
    expect(restored.name, 'Server 1');
    expect(restored.cc, 'ZA');
  });
  String b64(String s) => base64.encode(utf8.encode(s));
  Map<String, dynamic> profile(String host, String name) => {
    'remarks': name,
    'outbounds': [
      {
        'protocol': 'vless',
        'tag': 'proxy',
        'settings': {
          'vnext': [
            {
              'address': host,
              'port': 443,
              'users': [
                {
                  'id': '00000000-0000-4000-8000-000000000001',
                  'encryption': 'none',
                },
              ],
            },
          ],
        },
        'streamSettings': {
          'network': 'xhttp',
          'security': 'reality',
          'realitySettings': {'publicKey': 'abc', 'serverName': 'example.com'},
          'xhttpSettings': {'path': '/secret'},
        },
      },
      {'protocol': 'freedom', 'tag': 'direct'},
    ],
  };
  test(
    'bot HTTP subscription is downloaded and all base64 nodes extracted',
    () async {
      final result = await fetchSubscription(
        'https://example.com/sub/private',
        loader: (u, client) async => http.Response(b64('$a\n$b'), 200),
      );
      expect(result.servers.length, 2);
      expect(result.servers.map((n) => n.host), [
        'one.example.com',
        'two.example.com',
      ]);
    },
  );
  test(
    'provider identity challenge takes priority over generic device limit',
    () async {
      var calls = 0;
      final result = await fetchSubscription(
        'https://example.com/sub/private',
        loader: (uri, client) async {
          calls++;
          return calls == 1
              ? http.Response(
                  '',
                  200,
                  headers: {
                    'x-hwid-limit': 'true',
                    'x-hwid-not-supported': 'true',
                  },
                )
              : http.Response(a, 200);
        },
      );
      expect(calls, 2);
      expect(result.servers.length, 1);
    },
  );
  test(
    'identified device refusal is surfaced without changing identity',
    () async {
      var calls = 0;
      await expectLater(
        fetchSubscription(
          'https://example.com/sub/private',
          loader: (uri, client) async {
            calls++;
            return http.Response(
              '',
              200,
              headers: {'x-hwid-limit': 'true', 'x-hwid-not-supported': 'true'},
            );
          },
        ),
        throwsA(
          isA<SubException>().having((e) => e.code, 'code', 'device_limit'),
        ),
      );
      expect(calls, 2);
    },
  );
  test('nested base64 and URL safe base64', () {
    expect(extractLinks(b64(b64('$a\n$b'))).length, 2);
    expect(
      extractLinks(
        base64Url.encode(utf8.encode('$a\n$b')).replaceAll('=', ''),
      ).length,
      2,
    );
  });
  test('space separated links and CRLF', () {
    expect(extractLinks('$a $b').length, 2);
    expect(extractLinks('$a\r\n$b').length, 2);
  });
  test('JSON array preserves all profiles and XHTTP fields', () {
    final links = extractLinks(
      jsonEncode([
        profile('one.example.com', 'One'),
        profile('two.example.com', 'Two'),
      ]),
    );
    expect(links.length, 2);
    expect(parseLink(links.first)?.name, 'One');
    final raw = jsonDecode(
      b64decode(links.first.split('://').last.split('#').first),
    );
    expect(
      raw['outbounds'][0]['streamSettings']['xhttpSettings']['path'],
      '/secret',
    );
  });
  test('base64 JSON profiles are not treated as one URI', () {
    expect(
      extractLinks(
        b64(
          jsonEncode([
            profile('one.example.com', 'One'),
            profile('two.example.com', 'Two'),
          ]),
        ),
      ).length,
      2,
    );
  });
  test('sing-box outbounds ignore selectors and direct', () {
    final links = extractLinks(
      jsonEncode({
        'outbounds': [
          {'type': 'selector', 'tag': 'auto'},
          {
            'type': 'vless',
            'tag': 'France',
            'server': 'fr.example.com',
            'server_port': 443,
            'uuid': 'id',
          },
          {
            'type': 'trojan',
            'tag': 'NL',
            'server': 'nl.example.com',
            'server_port': 443,
            'password': 'x',
          },
          {'type': 'direct', 'tag': 'direct'},
        ],
      }),
    );
    expect(links.length, 2);
    expect(parseLink(links.last)?.host, 'nl.example.com');
  });
  test('Clash YAML list imports every proxy', () {
    final links = extractLinks(
      'proxies:\n  - name: Netherlands\n    type: vless\n    server: nl.example.com\n    port: 443\n    uuid: test\n    tls: true\n  - name: Finland\n    type: trojan\n    server: fi.example.com\n    port: 443\n    password: test\n',
    );
    expect(links.length, 2);
    expect(parseLink(links.first)?.host, 'nl.example.com');
  });
  test('wrapped app subscription URLs normalize', () {
    for (final url in [
      'happ://add/https://example.com/sub/a',
      'v2rayng://install-sub?url=https%3A%2F%2Fexample.com%2Fsub%2Fa',
      'hiddify://import/https%3A%2F%2Fexample.com%2Fsub%2Fa',
    ]) {
      expect(normalizeSubscriptionUrl(url), 'https://example.com/sub/a');
      expect(detectInput(url), InputKind.subscription);
    }
  });
  test('bad URI does not become a phantom server', () {
    expect(parseLink('vless://broken'), isNull);
    expect(parseLink('vmess://not-json'), isNull);
  });
  test(
    'unsupported-client placeholder retries compatibility request',
    () async {
      var calls = 0;
      final result = await fetchSubscription(
        'https://example.com/sub/a',
        loader: (u, client) async {
          calls++;
          return http.Response(
            calls == 1
                ? 'vless://x@0.0.0.0:443#App%20not%20supported'
                : '$a\n$b',
            200,
          );
        },
      );
      expect(calls, 2);
      expect(result.servers.length, 2);
    },
  );
  test(
    'all placeholder responses report real error rather than one fake server',
    () async {
      await expectLater(
        fetchSubscription(
          'https://example.com/sub/a',
          loader: (u, c) async =>
              http.Response('vless://x@0.0.0.0:443#App%20not%20supported', 200),
        ),
        throwsA(
          isA<SubException>().having(
            (e) => e.code,
            'code',
            'unsupported_client',
          ),
        ),
      );
    },
  );
  test('HTML response is rejected', () {
    expect(
      () =>
          parseSubscriptionResponse(http.Response('<html>Log in</html>', 200)),
      throwsA(
        isA<SubException>().having((e) => e.code, 'code', 'html_subscription'),
      ),
    );
  });
  test('metadata and UTF-8 response are preserved', () {
    final response = http.Response.bytes(
      utf8.encode('$a\n$b'),
      200,
      headers: {
        'subscription-userinfo':
            'upload=10; download=20; total=100; expire=2000000000',
        'profile-title': 'base64:${b64('Моя подписка')}',
      },
    );
    final data = parseSubscriptionResponse(response);
    expect(data.title, 'Моя подписка');
    expect(data.used, 30);
    expect(data.total, 100);
  });
  test('WireGuard INI imports as a real endpoint without executing hooks', () {
    final body =
        '[Interface]\nPrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\nAddress = 10.0.0.2/32\nPostUp = this must never execute\n[Peer]\nPublicKey = AgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgI=\nEndpoint = example.com:51820\nAllowedIPs = 0.0.0.0/0\n';
    final links = extractLinks(body);
    expect(links.length, 1);
    expect(parseLink(links.first)?.kind, 'wireguard');
    expect(parseLink(links.first)?.host, 'example.com');
  });
  test(
    'device identity requirement retries same client then imports all nodes',
    () async {
      var calls = 0;
      final clients = <String>[];
      final result = await fetchSubscription(
        'https://example.com/sub',
        loader: (uri, client) async {
          calls++;
          clients.add(client);
          return calls == 1
              ? http.Response(
                  'placeholder',
                  200,
                  headers: {'x-hwid-not-supported': 'true'},
                )
              : http.Response('$a\n$b', 200);
        },
      );
      expect(calls, 2);
      expect(clients[0], clients[1]);
      expect(result.servers.length, 2);
    },
  );
  test('device limit stops retries and preserves specific error', () async {
    var calls = 0;
    await expectLater(
      fetchSubscription(
        'https://example.com/sub',
        loader: (uri, client) async {
          calls++;
          return http.Response(
            'placeholder',
            200,
            headers: {'x-hwid-max-devices-reached': 'true'},
          );
        },
      ),
      throwsA(
        isA<SubException>().having((e) => e.code, 'code', 'device_limit'),
      ),
    );
    expect(calls, 1);
  });
}
