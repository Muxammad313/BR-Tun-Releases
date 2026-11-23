import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/settings.dart';
import '../../vpn/controller.dart';
import '../../vpn/network_history.dart';
import '../fx/anim_icon.dart';
import '../widgets/glass_card.dart';
import '../widgets/helpers.dart';

class QualityPage extends StatefulWidget {
  const QualityPage({super.key});
  @override
  State<QualityPage> createState() => _QualityPageState();
}

class _QualityPageState extends State<QualityPage> {
  bool _running = false, _diagnosing = false;
  bool? _internet, _server;
  String? _selected;
  Future<void> _run() async {
    if (_running) return;
    setState(() => _running = true);
    try {
      final c = context.read<VpnController>();
      await c.pingMany(c.allNodes);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _diagnose() async {
    if (_diagnosing) return;
    setState(() {
      _diagnosing = true;
      _internet = null;
      _server = null;
    });
    final c = context.read<VpnController>();
    final node = c.selected?.isAuto == false
        ? c.selected
        : (c.allNodes.isEmpty ? null : c.allNodes.first);
    final internet = await c.ipInfo();
    if (node != null) await c.pingMany([node]);
    if (mounted)
      setState(() {
        _diagnosing = false;
        _internet = internet != null;
        _server = node == null ? false : c.pings[node.id] != null;
      });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>(),
        s = context.watch<SettingsStore>();
    final nodes = c.allNodes.toList()
      ..sort(
        (a, b) => (c.history.summary(a.id).score ?? double.infinity).compareTo(
          c.history.summary(b.id).score ?? double.infinity,
        ),
      );
    final id = nodes.any((n) => n.id == _selected)
        ? _selected
        : nodes.firstOrNull?.id;
    final samples = id == null ? <LatencySample>[] : c.history.samples(id);
    final quality = QualitySummary(samples);
    final days = c.history.traffic.keys.toList()..sort();
    final recent = days.reversed.take(14).toList().reversed.toList();
    final maximum = recent.fold<double>(
      1,
      (v, d) => math.max(v, c.history.traffic[d]!.reduce((a, b) => a + b)),
    );
    final p = context.pal;
    Widget note(String key) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        tr(context, key),
        style: TextStyle(color: p.muted, height: 1.5),
      ),
    );
    return Scaffold(
      backgroundColor: context.pal.bgBottom,
      appBar: AppBar(title: Text(tr(context, 'quality'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        children: [
          Text(
            tr(context, 'quality_subtitle'),
            style: TextStyle(color: p.muted),
          ),
          const SizedBox(height: 10),
          Text(
            tr(context, 'quality_method'),
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _running ? null : _run,
            icon: AnimIcon(AI.gauge, loop: _running),
            label: Text(tr(context, 'quality_run')),
          ),
          const SizedBox(height: 16),
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'quality_history'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (nodes.isNotEmpty)
                  DropdownButton<String>(
                    value: id,
                    isExpanded: true,
                    items: [
                      for (final n in nodes)
                        DropdownMenuItem(
                          value: n.id,
                          child: Text(n.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _selected = v),
                  ),
                if (samples.isEmpty)
                  note('quality_empty')
                else ...[
                  const SizedBox(height: 20),
                  TweenAnimationBuilder<double>(
                    key: ValueKey('$id-${samples.length}'),
                    duration: Duration(milliseconds: s.fx ? 650 : 0),
                    tween: Tween(begin: 0, end: 1),
                    builder: (_, v, _) => SizedBox(
                      height: 160,
                      child: CustomPaint(
                        painter: _LatencyPainter(
                          samples,
                          context.accent,
                          p.muted,
                          v,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 24,
                    runSpacing: 14,
                    children: [
                      _Metric(
                        'TCP',
                        quality.median == null
                            ? '—'
                            : '${quality.median!.round()} ms',
                      ),
                      _Metric(
                        tr(context, 'quality_jitter'),
                        quality.jitter == null
                            ? '—'
                            : '${quality.jitter!.round()} ms',
                      ),
                      _Metric(
                        tr(context, 'quality_success'),
                        '${(quality.availability * 100).round()}%',
                      ),
                      _Metric(
                        tr(context, 'quality_checks'),
                        '${quality.checks}',
                      ),
                    ],
                  ),
                ],
                note('quality_note'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'traffic_days'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 22),
                if (recent.isEmpty)
                  note('quality_empty')
                else
                  SizedBox(
                    height: 150,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final d in recent)
                          Expanded(
                            child: Tooltip(
                              message:
                                  '$d: ${fmtBytes(c.history.traffic[d]!.reduce((a, b) => a + b).round())}',
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    AnimatedContainer(
                                      duration: Duration(
                                        milliseconds: s.fx ? 500 : 0,
                                      ),
                                      height: math.max(
                                        3,
                                        115 *
                                            c.history.traffic[d]!.reduce(
                                              (a, b) => a + b,
                                            ) /
                                            maximum,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(5),
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            context.accent,
                                            context.accent.withValues(
                                              alpha: .15,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      d.substring(8),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: p.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                note('traffic_note'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'profile'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final profile in ['work', 'stream', 'games'])
                      ActionChip(
                        avatar: AnimIcon(
                          profile == 'work'
                              ? AI.folder
                              : profile == 'stream'
                              ? AI.play
                              : AI.bolt,
                          size: 18,
                        ),
                        label: Text(tr(context, 'profile_$profile')),
                        onPressed: () {
                          s.setRouting(profile == 'work' ? 'smart' : 'global');
                          s.setDns('cloudflare');
                          s.toggle('mux', false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(tr(context, 'apply_next'))),
                          );
                        },
                      ),
                  ],
                ),
                note('profile_note'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _diagnosing ? null : _diagnose,
            icon: AnimIcon(AI.search, loop: _diagnosing),
            label: Text(tr(context, 'quality_diagnose')),
          ),
          if (_internet != null) ...[
            const SizedBox(height: 12),
            for (final entry in [
              ('diagnose_internet', _internet),
              ('diagnose_server', _server),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  entry.$2 == true
                      ? Icons.check_circle_outline
                      : Icons.error_outline,
                  color: entry.$2 == true ? context.accent : p.warn,
                ),
                title: Text(tr(context, entry.$1)),
                subtitle: Text(
                  tr(
                    context,
                    entry.$2 == true ? 'diagnose_ok' : 'diagnose_failed',
                  ),
                ),
              ),
            note('diagnose_tls_note'),
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      ),
      Text(label, style: TextStyle(fontSize: 12, color: context.pal.muted)),
    ],
  );
}

class _LatencyPainter extends CustomPainter {
  _LatencyPainter(this.samples, this.color, this.muted, this.progress);
  final List<LatencySample> samples;
  final Color color, muted;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final height = size.height - 22, width = size.width - 42;
    final maxMs = samples
        .fold<int>(100, (v, s) => math.max(v, s.ms ?? 0))
        .toDouble();
    final grid = Paint()
      ..color = muted.withValues(alpha: .15)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(width, y), grid);
      final t = TextPainter(
        text: TextSpan(
          text: '${(maxMs * (1 - i / 3)).round()}',
          style: TextStyle(color: muted, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, Offset(width + 6, y - 4));
    }
    final earliest = samples.first.time.millisecondsSinceEpoch;
    final range = math.max(
      1,
      samples.last.time.millisecondsSinceEpoch - earliest,
    );
    final path = Path();
    bool started = false;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, -5, width * progress + 2, height + 10));
    for (final s in samples) {
      final x = samples.length == 1
          ? width / 2
          : width * (s.time.millisecondsSinceEpoch - earliest) / range;
      if (s.ms == null) {
        started = false;
        canvas.drawCircle(
          Offset(x, height - 2),
          3,
          Paint()..color = const Color(0xFFE57C7C),
        );
        continue;
      }
      final y = height * (1 - s.ms! / maxMs);
      if (started) {
        path.lineTo(x, y);
      } else {
        path.moveTo(x, y);
        started = true;
      }
      canvas.drawCircle(Offset(x, y), 2.5, Paint()..color = color);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
    final label = TextPainter(
      text: TextSpan(
        text:
            '${two(samples.first.time.hour)}:${two(samples.first.time.minute)} — ${two(samples.last.time.hour)}:${two(samples.last.time.minute)}',
        style: TextStyle(color: muted, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(0, height + 8));
  }

  @override
  bool shouldRepaint(covariant _LatencyPainter old) =>
      old.samples != samples ||
      old.color != color ||
      old.progress != progress ||
      old.muted != muted;
}
