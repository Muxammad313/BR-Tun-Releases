import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../fx/fx.dart';

/// Vector interpretation of the supplied B / shield / orbit emblem.
/// No bitmap, background rectangle or raster clipping is involved.
class BrandMark extends StatefulWidget {
  const BrandMark({super.key, this.size = 96, this.animate = false});
  final double size;
  final bool animate;
  @override
  State<BrandMark> createState() => _BrandMarkState();
}

class _BrandMarkState extends State<BrandMark>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6500),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BrandMark old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.animate && fxEnabled(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.animate && fxEnabled(context);
    final light = Theme.of(context).brightness == Brightness.light;
    return Semantics(
      image: true,
      label: 'BR Tun — серебряный щит',
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => CustomPaint(
              painter: BrandOutlinePainter(
                progress: enabled ? (_c.value / .62).clamp(0.0, 1.0) : 1,
                opacity: enabled && _c.value > .92 ? (1 - _c.value) / .08 : 1,
                light: light,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BrandOutlinePainter extends CustomPainter {
  BrandOutlinePainter({
    required this.progress,
    this.opacity = 1,
    this.light = false,
  });
  final double progress, opacity;
  final bool light;
  static List<Path> paths() => [
    Path()
      ..moveTo(320, 91)
      ..cubicTo(368, 120, 436, 142, 493, 158)
      ..lineTo(493, 278)
      ..cubicTo(490, 384, 419, 472, 320, 526)
      ..cubicTo(221, 472, 150, 384, 147, 278)
      ..lineTo(147, 158)
      ..cubicTo(204, 142, 272, 120, 320, 91)
      ..close(),
    Path()
      ..moveTo(210, 190)
      ..lineTo(356, 190)
      ..cubicTo(448, 190, 464, 245, 408, 287)
      ..cubicTo(469, 323, 442, 411, 355, 414)
      ..lineTo(190, 414)
      ..lineTo(255, 318)
      ..lineTo(310, 318)
      ..lineTo(279, 366)
      ..lineTo(350, 366)
      ..cubicTo(393, 366, 409, 327, 366, 325)
      ..lineTo(292, 325)
      ..lineTo(323, 277)
      ..lineTo(359, 277)
      ..cubicTo(400, 277, 410, 237, 360, 237)
      ..lineTo(244, 237)
      ..close(),
    Path()
      ..moveTo(159, 326)
      ..cubicTo(25, 439, 149, 433, 322, 345)
      ..cubicTo(491, 260, 606, 141, 481, 180),
    Path()
      ..moveTo(155, 350)
      ..cubicTo(87, 417, 224, 368, 347, 301)
      ..cubicTo(453, 244, 525, 187, 491, 184),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 640, size.height / 640);
    final outline = paths();
    final lengths = outline
        .map(
          (path) =>
              path.computeMetrics().fold<double>(0, (a, m) => a + m.length),
        )
        .toList();
    var remaining = lengths.fold<double>(0, (a, b) => a + b) * progress;
    final shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: light
          ? [
              const Color(0xff687078),
              const Color(0xff25282c),
              const Color(0xff9da5ac),
              const Color(0xff34393e),
            ]
          : [
              const Color(0xff8e969e),
              const Color(0xffe8edf1),
              const Color(0xff7c858e),
              const Color(0xffc4ccd3),
            ],
      stops: const [0, .35, .65, 1],
    ).createShader(const Rect.fromLTWH(90, 90, 460, 450));
    Offset? pen;
    for (var i = 0; i < outline.length; i++) {
      if (remaining <= 0) break;
      final path = outline[i];
      if (i == 1 && progress > .8)
        canvas.drawPath(
          path,
          Paint()
            ..color = (light ? Colors.black : Colors.white).withValues(
              alpha: .055 * ((progress - .8) / .2) * opacity,
            ),
        );
      for (final metric in path.computeMetrics()) {
        final end = math.min(remaining, metric.length);
        final trace = metric.extractPath(0, end);
        canvas.drawPath(
          trace,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = i < 2 ? 3.4 : 4.8
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..shader = shader
            ..color = Colors.white.withValues(alpha: opacity),
        );
        if (end < metric.length)
          pen = metric.getTangentForOffset(end)?.position;
        remaining -= metric.length;
      }
    }
    if (progress < 1 && pen != null) {
      canvas.drawCircle(
        pen,
        5,
        Paint()
          ..color = (light ? Colors.black : Colors.white).withValues(
            alpha: .12 * opacity,
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawCircle(
        pen,
        2.1,
        Paint()
          ..color = (light ? const Color(0xff525a62) : const Color(0xfff0f2f4))
              .withValues(alpha: opacity),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BrandOutlinePainter old) =>
      old.progress != progress || old.opacity != opacity || old.light != light;
}
