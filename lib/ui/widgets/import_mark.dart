import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../fx/fx.dart';

/// Quiet stacked-card animation with a traveling import stroke.
class ImportMark extends StatefulWidget {
  const ImportMark({super.key, this.size = 90});
  final double size;
  @override
  State<ImportMark> createState() => _ImportMarkState();
}

class _ImportMarkState extends State<ImportMark>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (fxEnabled(context)) {
      _c.repeat();
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          painter: _ImportPainter(
            _c.value,
            context.accent,
            context.pal.bgBottom,
            context.pal.text,
          ),
        ),
      ),
    ),
  );
}

class _ImportPainter extends CustomPainter {
  _ImportPainter(this.t, this.accent, this.bg, this.ink);
  final double t;
  final Color accent, bg, ink;
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 100);
    final lift = math.sin(t * math.pi * 2) * 2;
    for (var i = 2; i >= 0; i--) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(17 + i * 5, 14 + i * 7 + (i == 0 ? lift : 0), 58, 66),
        const Radius.circular(12),
      );
      c.drawRRect(
        rect,
        Paint()
          ..color = Color.alphaBlend(
            accent.withValues(alpha: .08 + i * .025),
            bg,
          ),
      );
      c.drawRRect(
        rect,
        Paint()
          ..color = ink.withValues(alpha: i == 0 ? 0.6 : 0.15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == 0 ? 1.3 : .8,
      );
    }
    final p = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawLine(Offset(46, 35 + lift), Offset(46, 57 + lift), p);
    c.drawPath(
      Path()
        ..moveTo(39, 50 + lift)
        ..lineTo(46, 57 + lift)
        ..lineTo(53, 50 + lift),
      p,
    );
    c.drawPath(
      Path()
        ..moveTo(31, 61 + lift)
        ..lineTo(31, 67 + lift)
        ..lineTo(61, 67 + lift)
        ..lineTo(61, 61 + lift),
      p..color = ink.withValues(alpha: .65),
    );
    final dotY = 30 + ((t * 2) % 1) * 30;
    c.drawCircle(
      Offset(46, dotY),
      1.6,
      Paint()..color = accent.withValues(alpha: .5),
    );
  }

  @override
  bool shouldRepaint(_ImportPainter old) =>
      old.t != t || old.accent != accent || old.bg != bg || old.ink != ink;
}
