import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../vpn/range_util.dart';
import '../fx/fx.dart';

/// Окно «Фрагментация и шумы»: готовые профили и точная настройка Xray.
Future<void> showFragmentSheet(BuildContext context, SettingsStore s) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FragmentSheet(s: s),
  );
}

/// Короткая подпись для строки в настройках.
String fragmentSummary(BuildContext context, SettingsStore s) {
  if (!s.fragment && !s.noise) return tr(context, 'frag_off');
  final ms = tr(context, 'ms');
  final parts = <String>[
    if (s.fragment) '${s.fragLength} · ${s.fragInterval} $ms',
    if (s.noise) tr(context, 'noise'),
  ];
  return parts.join(' + ');
}

// id, ключ названия, какие пакеты, длина, пауза
const _presets = <(String, String, String, String, String)>[
  ('std', 'frag_p_std', 'tlshello', '100-200', '10-20'),
  ('soft', 'frag_p_soft', 'tlshello', '200-400', '5-10'),
  ('strong', 'frag_p_strong', 'tlshello', '10-30', '10-20'),
  ('wide', 'frag_p_wide', '1-3', '50-100', '10-20'),
];

class _FragmentSheet extends StatelessWidget {
  const _FragmentSheet({required this.s});
  final SettingsStore s;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListenableBuilder(
      listenable: s,
      builder: (ctx, _) {
        final (lenA, lenB) = splitRange(s.fragLength, 100, 200);
        final (intA, intB) = splitRange(s.fragInterval, 10, 20);
        final (nzA, nzB) = splitRange(s.noisePacket, 10, 20);
        final (ndA, ndB) = splitRange(s.noiseDelay, 10, 16);
        final ms = tr(ctx, 'ms');
        final bytes = tr(ctx, 'frag_bytes');

        return Container(
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Color.alphaBlend(p.card, p.bgBottom),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: p.cardBorder),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(ctx, 'frag_tune'),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: s.resetFragParams,
                      child: Text(tr(ctx, 'frag_reset')),
                    ),
                  ],
                ),
                Text(
                  tr(ctx, 'frag_tune_d'),
                  style: TextStyle(color: p.muted, fontSize: 14.5),
                ),
                const SizedBox(height: 14),
                Appear(
                  index: 0,
                  kind: FxKind.zoomInSoft,
                  child: _FragmentPreview(s: s),
                ),
                const SizedBox(height: 10),
                Appear(
                  index: 1,
                  child: _SwitchTile(
                    title: tr(ctx, 'fragment'),
                    subtitle: tr(ctx, 'fragment_d'),
                    value: s.fragment,
                    onChanged: (v) => s.toggle('fragment', v),
                  ),
                ),
                Appear(
                  index: 2,
                  child: _Dim(
                    active: s.fragment,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Label(tr(ctx, 'frag_presets')),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (id, key, pk, len, iv) in _presets)
                              ChoiceChip(
                                label: Text(tr(ctx, key)),
                                selected:
                                    s.fragPackets == pk &&
                                    s.fragLength == len &&
                                    s.fragInterval == iv,
                                onSelected: (_) => s.setFragParams(
                                  packets: pk,
                                  length: len,
                                  interval: iv,
                                ),
                                key: ValueKey('preset_$id'),
                              ),
                          ],
                        ),
                        _Label(tr(ctx, 'frag_packets')),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(tr(ctx, 'frag_pk_tls')),
                              selected: s.fragPackets == 'tlshello',
                              onSelected: (_) =>
                                  s.setFragParams(packets: 'tlshello'),
                            ),
                            ChoiceChip(
                              label: Text(tr(ctx, 'frag_pk_13')),
                              selected: s.fragPackets == '1-3',
                              onSelected: (_) =>
                                  s.setFragParams(packets: '1-3'),
                            ),
                            ChoiceChip(
                              label: Text(tr(ctx, 'frag_pk_15')),
                              selected: s.fragPackets == '1-5',
                              onSelected: (_) =>
                                  s.setFragParams(packets: '1-5'),
                            ),
                          ],
                        ),
                        _RangeBlock(
                          title: tr(ctx, 'frag_length'),
                          value: '$lenA–$lenB $bytes',
                          min: 1,
                          max: 500,
                          a: lenA,
                          b: lenB,
                          onChanged: (a, b) => s.setFragParams(length: '$a-$b'),
                        ),
                        _RangeBlock(
                          title: tr(ctx, 'frag_interval'),
                          value: '$intA–$intB $ms',
                          min: 0,
                          max: 100,
                          a: intA,
                          b: intB,
                          onChanged: (a, b) =>
                              s.setFragParams(interval: '$a-$b'),
                        ),
                        Text(
                          tr(ctx, 'frag_need_tls'),
                          style: TextStyle(color: p.muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Divider(height: 1, color: p.cardBorder),
                const SizedBox(height: 10),
                Appear(
                  index: 3,
                  child: _SwitchTile(
                    title: tr(ctx, 'noise'),
                    subtitle: tr(ctx, 'noise_d'),
                    value: s.noise,
                    onChanged: (v) => s.toggle('noise', v),
                  ),
                ),
                Appear(
                  index: 4,
                  child: _Dim(
                    active: s.noise,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _RangeBlock(
                          title: tr(ctx, 'noise_size'),
                          value: '$nzA–$nzB $bytes',
                          min: 1,
                          max: 200,
                          a: nzA,
                          b: nzB,
                          onChanged: (a, b) =>
                              s.setNoiseParams(packet: '$a-$b'),
                        ),
                        _RangeBlock(
                          title: tr(ctx, 'noise_delay'),
                          value: '$ndA–$ndB $ms',
                          min: 1,
                          max: 100,
                          a: ndA,
                          b: ndB,
                          onChanged: (a, b) => s.setNoiseParams(delay: '$a-$b'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tr(ctx, 'apply_next'),
                  style: TextStyle(color: p.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
  );
}

/// Затемняет и блокирует блок, пока его главный переключатель выключен.
class _Dim extends StatelessWidget {
  const _Dim({required this.active, required this.child});
  final bool active;
  final Widget child;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !active,
    child: AnimatedOpacity(
      opacity: active ? 1 : 0.42,
      duration: Duration(milliseconds: fxEnabled(context) ? 260 : 0),
      curve: Curves.easeOutCubic,
      child: child,
    ),
  );
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Pressable(
      kind: PressKind.soft,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: p.muted, fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _RangeBlock extends StatelessWidget {
  const _RangeBlock({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.a,
    required this.b,
    required this.onChanged,
  });
  final String title, value;
  final int min, max, a, b;
  final void Function(int a, int b) onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final lo = a.clamp(min, max).toDouble();
    final hi = b.clamp(min, max).toDouble();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(value, style: TextStyle(color: p.muted, fontSize: 15)),
            ],
          ),
          RangeSlider(
            values: RangeValues(lo, hi),
            min: min.toDouble(),
            max: max.toDouble(),
            onChanged: (r) => onChanged(r.start.round(), r.end.round()),
          ),
        ],
      ),
    );
  }
}

/// Живая схема: один TLS-пакет делится на фрагменты так, как задано в настройках.
/// По схеме бежит мягкая подсветка. При выключенных эффектах рисуется один спокойный кадр.
class _FragmentPreview extends StatefulWidget {
  const _FragmentPreview({required this.s});
  final SettingsStore s;

  @override
  State<_FragmentPreview> createState() => _FragmentPreviewState();
}

class _FragmentPreviewState extends State<_FragmentPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  void _sync() {
    if (fxEnabled(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
      _c.value = .55;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_FragmentPreview old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final p = context.pal;
    final motion = fxEnabled(context);
    final (la, lb) = splitRange(s.fragLength, 100, 200);
    final (ia, ib) = splitRange(s.fragInterval, 10, 20);
    final len = math.max(1, (la + lb) / 2);
    final gap = (ia + ib) / 2;
    final n = s.fragment ? (_helloBytes / len).ceil().clamp(1, 14).toInt() : 1;
    final dur = Duration(milliseconds: motion ? 380 : 0);

    var caption = s.fragment
        ? tr(context, 'frag_preview')
              .replaceAll('{n}', '$n')
              .replaceAll('{len}', '${len.round()}')
              .replaceAll('{ms}', '${gap.round()}')
        : tr(context, 'frag_preview_off');
    if (s.noise) caption = '$caption ${tr(context, 'frag_preview_noise')}';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: p.card,
        border: Border.all(color: p.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 84,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: len.toDouble()),
              duration: dur,
              curve: Curves.easeOutCubic,
              builder: (_, l, __) => TweenAnimationBuilder<double>(
                tween: Tween<double>(end: gap),
                duration: dur,
                curve: Curves.easeOutCubic,
                builder: (_, g, __) => CustomPaint(
                  size: Size.infinite,
                  painter: _PreviewPainter(
                    t: _c,
                    accent: context.accent,
                    base: p.cardBorder,
                    textColor: p.muted,
                    on: s.fragment,
                    noise: s.noise,
                    len: l,
                    gap: g,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: Duration(milliseconds: motion ? 220 : 0),
            child: Text(
              caption,
              key: ValueKey(caption),
              style: TextStyle(color: p.muted, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Примерный размер TLS ClientHello в байтах. Нужен только для схемы.
const double _helloBytes = 517;

class _PreviewPainter extends CustomPainter {
  _PreviewPainter({
    required this.t,
    required this.accent,
    required this.base,
    required this.textColor,
    required this.on,
    required this.noise,
    required this.len,
    required this.gap,
  }) : super(repaint: t);

  final Animation<double> t;
  final Color accent, base, textColor;
  final bool on, noise;
  final double len, gap;

  void _label(Canvas c, String text, Offset center, double maxW) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: textColor,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxW);
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final cy = size.height / 2;
    const bh = 38.0;
    final phase = t.value;

    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = base;

    // 1. Исходный пакет. В начале каждого цикла мягко вспыхивает.
    final srcW = math.min(w * .28, 110.0);
    final pulse = (1 - phase / .2).clamp(0.0, 1.0);
    final src = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, cy - bh / 2, srcW, bh),
      const Radius.circular(12),
    );
    if (pulse > 0) {
      canvas.drawRRect(
        src.inflate(2 + 4 * pulse),
        Paint()
          ..color = accent.withOpacity(.24 * pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
    canvas.drawRRect(
      src,
      fill..color = Color.lerp(base.withOpacity(.35), accent, .55 * pulse)!,
    );
    canvas.drawRRect(src, line);
    _label(canvas, 'TLS hello', src.center, srcW - 8);

    // 2. Стрелка: три шеврона загораются по очереди.
    final ax = srcW + 12;
    for (var i = 0; i < 3; i++) {
      final k = ((phase * 3.2) - 0.18 - i * .22).clamp(0.0, 1.0);
      final a = (1 - (k - .5).abs() * 2).clamp(0.0, 1.0);
      final x = ax + i * 11;
      canvas.drawPath(
        Path()
          ..moveTo(x, cy - 7)
          ..lineTo(x + 6, cy)
          ..lineTo(x, cy + 7),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Color.lerp(base, accent, a)!,
      );
    }

    // 3. Фрагменты.
    final x0 = ax + 46;
    final regionW = math.max(40.0, w - x0);
    final n = on ? (_helloBytes / len).ceil().clamp(1, 14).toInt() : 1;
    final gapPx = on ? 3 + 9 * (gap / 60).clamp(0.0, 1.0) : 0.0;
    final noiseW = (on || noise) && noise ? 3 * 8 + 3 * 4 : 0;
    final avail = math.max(20.0, regionW - noiseW - gapPx * (n - 1));

    final weights = [
      for (var i = 0; i < n; i++) .65 + .7 * (((i * 7 + 3) % 5) / 4),
    ];
    final sum = weights.fold<double>(0, (a, b) => a + b);

    var x = x0;
    if (noise) {
      for (var i = 0; i < 3; i++) {
        final flick = (.35 + .35 * math.sin(phase * math.pi * 6 + i * 1.7))
            .clamp(0.15, .75);
        final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, cy - 9, 8, 18),
          const Radius.circular(4),
        );
        canvas.drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = accent.withOpacity(flick),
        );
        x += 12;
      }
    }

    final head = phase * (n + 4) - 1.2;
    for (var i = 0; i < n; i++) {
      final bw = math.max(6.0, avail * weights[i] / sum);
      final lit = (1 - (head - i).abs() / 1.8).clamp(0.0, 1.0);
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, cy - bh / 2, bw, bh),
        Radius.circular(math.min(10.0, bw / 2)),
      );
      if (lit > .45) {
        canvas.drawRRect(
          r.inflate(1.5),
          Paint()
            ..color = accent.withOpacity(.22 * lit)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
        );
      }
      canvas.drawRRect(
        r,
        fill..color = Color.lerp(base.withOpacity(.35), accent, .8 * lit)!,
      );
      canvas.drawRRect(r, line);
      x += bw + gapPx;
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter o) =>
      o.on != on ||
      o.noise != noise ||
      o.len != len ||
      o.gap != gap ||
      o.accent != accent ||
      o.base != base;
}
