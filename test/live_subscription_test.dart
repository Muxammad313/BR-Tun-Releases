import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:brovpn/vpn/local_bridge.dart';
import 'package:brovpn/vpn/sub_service.dart';

void main() {
  final url = Platform.environment['BRTUN_SUBSCRIPTION_URL'];
  test(
    'authorized live provider response imports every real endpoint',
    () async {
      final result = await fetchSubscription(
        url!,
        loader: (uri, client) async {
          final data = await LocalBridge.call('/api/local/subscription', {
            'url': uri.toString(),
            'client': 'BRTun/0.4',
            'send_device_id': true,
          });
          return http.Response(
            data['body'] as String,
            200,
            headers: (data['headers'] as Map).map(
              (k, v) => MapEntry(k.toString().toLowerCase(), v.toString()),
            ),
          );
        },
      );
      expect(result.servers.length, greaterThan(1));
      expect(
        result.servers.every(
          (s) =>
              s.host.isNotEmpty && !['0.0.0.0', '127.0.0.1'].contains(s.host),
        ),
        isTrue,
      );
      // No addresses, names, UUIDs or subscription tokens enter the test log.
      print(
        'Verified live import: ${result.servers.length} servers; protocols: ${result.servers.map((s) => s.kind).toSet().join(', ')}',
      );
    },
    skip: url == null
        ? 'Set BRTUN_SUBSCRIPTION_URL for an authorized private integration check'
        : false,
  );
}
