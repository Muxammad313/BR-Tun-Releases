import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:brovpn/vpn/network_history.dart';
import 'package:brovpn/vpn/backup_cipher.dart';
import 'package:brovpn/core/product_l10n.dart';

void main() {
  test('new product translations have matching keys', () {
    expect(productText['ru']!.keys.toSet(), productText['en']!.keys.toSet());
  });
  test('history penalizes instability and failures and expires at 24h', () {
    var now = DateTime(2026, 11, 15, 12);
    final h = NetworkHistory(clock: () => now);
    for (final ms in [100, 102, 98, 100]) {
      h.recordPing('stable', ms);
      now = now.add(const Duration(seconds: 1));
    }
    for (final ms in <int?>[60, 300, null, 40]) {
      h.recordPing('unstable', ms);
      now = now.add(const Duration(seconds: 1));
    }
    expect(h.summary('stable').score!, lessThan(h.summary('unstable').score!));
    expect(h.summary('unstable').availability, .75);
    final saved = h.encode(),
        restored = NetworkHistory(clock: () => now)..restore(saved);
    expect(restored.summary('stable').checks, 4);
    now = now.add(const Duration(hours: 25));
    expect(restored.samples('stable'), isEmpty);
  });
  test('history is bounded and rejects invalid traffic', () {
    var now = DateTime(2025, 1, 1);
    final h = NetworkHistory(clock: () => now);
    for (var i = 0; i < 400; i++) {
      h.recordTraffic(10, 20);
      now = now.add(const Duration(days: 1));
    }
    expect(h.traffic.length, 365);
    h.recordTraffic(double.nan, 20);
    expect(h.traffic.length, 365);
    for (var i = 0; i < 400; i++) h.recordPing('same', 1);
    expect(h.samples('same').length, 288);
    for (var i = 0; i < 150; i++) h.recordPing('node$i', 2);
    expect(h.latency.length, 128);
  });
  test(
    'encrypted backups randomize, authenticate, and reject wrong password',
    () async {
      const secret = 'correct-horse-battery';
      final a = await BackupCipher.encrypt('{"secret":"private-key"}', secret);
      final b = await BackupCipher.encrypt('{"secret":"private-key"}', secret);
      expect(a, isNot(b));
      expect(a, isNot(contains('private-key')));
      expect(await BackupCipher.decrypt(a, secret), '{"secret":"private-key"}');
      await expectLater(
        BackupCipher.decrypt(a, 'wrong-password'),
        throwsA(anything),
      );
      final tampered = jsonDecode(a) as Map<String, dynamic>;
      final bytes = base64Decode(tampered['box'] as String);
      bytes[15] ^= 1;
      tampered['box'] = base64Encode(bytes);
      await expectLater(
        BackupCipher.decrypt(jsonEncode(tampered), secret),
        throwsA(anything),
      );
      await expectLater(
        BackupCipher.encrypt('private', 'short'),
        throwsFormatException,
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
