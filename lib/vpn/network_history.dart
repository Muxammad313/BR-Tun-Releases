import 'dart:convert';
import 'dart:math' as math;

class LatencySample {
  const LatencySample(this.time, this.ms);
  final DateTime time;
  final int? ms;
}

class QualitySummary {
  QualitySummary(List<LatencySample> samples) {
    checks = samples.length;
    final values = samples.map((s) => s.ms).whereType<int>().toList()..sort();
    successes = values.length;
    if (values.isEmpty) return;
    median = values[values.length ~/ 2].toDouble();
    final ordered = samples.map((s) => s.ms).whereType<int>().toList();
    jitter = ordered.length < 2
        ? 0
        : [
                for (var i = 1; i < ordered.length; i++)
                  (ordered[i] - ordered[i - 1]).abs(),
              ].reduce((a, b) => a + b) /
              (ordered.length - 1);
    score = median! + jitter! * .7 + (1 - successes / checks) * 1200;
  }
  late int checks, successes;
  double? median, jitter, score;
  double get availability => checks == 0 ? 0 : successes / checks;
}

/// Bounded local measurements. No endpoints, names or credentials are stored.
class NetworkHistory {
  NetworkHistory({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;
  final DateTime Function() _clock;
  final Map<String, List<LatencySample>> latency = {};
  final Map<String, List<double>> traffic = {};

  void recordPing(String id, int? ms) {
    final values = latency.putIfAbsent(id, () => []);
    values.add(LatencySample(_clock(), ms != null && ms >= 0 ? ms : null));
    prune();
    if (latency.length > 128) {
      final oldest = latency.keys.reduce(
        (a, b) => latency[a]!.last.time.isBefore(latency[b]!.last.time) ? a : b,
      );
      latency.remove(oldest);
    }
  }

  void recordTraffic(double down, double up) {
    if (!down.isFinite || !up.isFinite || down < 0 || up < 0) return;
    final day = _clock().toIso8601String().substring(0, 10);
    final value = traffic.putIfAbsent(day, () => [0, 0]);
    value[0] += down;
    value[1] += up;
    prune();
  }

  void prune() {
    final cut = _clock().subtract(const Duration(hours: 24));
    for (final values in latency.values) {
      values.removeWhere((s) => s.time.isBefore(cut));
      if (values.length > 288) values.removeRange(0, values.length - 288);
    }
    latency.removeWhere((key, value) => value.isEmpty);
    final days = traffic.keys.toList()..sort();
    for (final day in days.take(math.max(0, days.length - 365)).toList()) {
      traffic.remove(day);
    }
  }

  List<LatencySample> samples(String id) {
    prune();
    return List.unmodifiable(latency[id] ?? []);
  }

  QualitySummary summary(String id) => QualitySummary(samples(id));
  String encode() => jsonEncode({
    'v': 1,
    'latency': {
      for (final entry in latency.entries)
        entry.key: [
          for (final s in entry.value) [s.time.millisecondsSinceEpoch, s.ms],
        ],
    },
    'traffic': traffic,
  });
  void restore(String? raw) {
    if (raw == null || raw.length > 3000000) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['v'] != 1) return;
      final readings = <String, List<LatencySample>>{};
      for (final entry in (decoded['latency'] as Map).entries.take(128)) {
        readings['${entry.key}'] = [
          for (final s
              in (entry.value as List).reversed.take(288).toList().reversed)
            LatencySample(
              DateTime.fromMillisecondsSinceEpoch(s[0] as int),
              s[1] as int?,
            ),
        ];
      }
      final volumes = <String, List<double>>{};
      for (final entry in (decoded['traffic'] as Map).entries) {
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch('${entry.key}')) continue;
        final values = (entry.value as List)
            .map((v) => (v as num).toDouble())
            .toList();
        if (values.length == 2 && values.every((v) => v.isFinite && v >= 0))
          volumes['${entry.key}'] = values;
      }
      latency.addAll(readings);
      traffic.addAll(volumes);
      prune();
    } catch (_) {
      /* Ignore corrupt history without touching subscriptions. */
    }
  }
}
