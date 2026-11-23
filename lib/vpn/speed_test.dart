import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'local_bridge.dart';

/// Простой тест скорости загрузки (Мбит/с): качает данные с speed.cloudflare.com до [limit] секунд.
/// Выдаёт текущую скорость каждые ~250 мс, последним значением — итоговую.
Stream<double> speedTest({Duration limit = const Duration(seconds: 8)}) async* {
  if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) {
    final job = await LocalBridge.call('/api/local/speed/start', {});
    final id = job['id'] as String;
    try {
      while (true) {
        final data = await LocalBridge.call('/api/local/speed/status', {
          'id': id,
        });
        if (data['state'] == 'error')
          throw StateError('speed_service_unavailable');
        yield (data['mbps'] as num).toDouble();
        if (data['state'] != 'running') break;
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    } finally {
      try {
        await LocalBridge.call('/api/local/speed/cancel', {'id': id});
      } catch (_) {}
    }
    return;
  }
  final client = http.Client();
  try {
    final req = http.Request(
      'GET',
      Uri.parse('https://speed.cloudflare.com/__down?bytes=25000000'),
    );
    final res = await client.send(req).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw StateError('HTTP ${res.statusCode}');
    final sw = Stopwatch()..start();
    var got = 0;
    var lastEmit = 0;
    await for (final chunk in res.stream.timeout(const Duration(seconds: 3))) {
      got += chunk.length;
      final ms = sw.elapsedMilliseconds;
      if (ms - lastEmit >= 250 && ms > 0) {
        lastEmit = ms;
        yield got * 8 / (ms / 1000) / 1e6;
      }
      if (ms >= limit.inMilliseconds) break;
    }
    final sec = sw.elapsedMilliseconds / 1000;
    if (sec > 0) yield got * 8 / sec / 1e6;
  } finally {
    client.close();
  }
}
