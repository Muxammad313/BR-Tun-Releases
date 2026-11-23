import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../fx/fx.dart';

import '../../core/theme.dart';

/// Живой график скорости: две плавные заливки (загрузка и отдача).
class SpeedGraph extends StatefulWidget {
  const SpeedGraph({
    super.key,
    required this.down,
    required this.up,
    this.height = 90,
  });
  final List<double> down, up;
  final double height;

  @override
  State<SpeedGraph> createState() => _SpeedGraphState();
}

class _SpeedGraphState extends State<SpeedGraph>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late List<double> _down = List.of(widget.down),
      _up = List.of(widget.up),
      _fromDown = List.of(widget.down),
      _fromUp = List.of(widget.up);
  List<double> blend(List<double> a, List<double> b, double t) {
    final length = math.max(2, math.max(a.length, b.length));
    double value(List<double> v, int i) => v.isEmpty
        ? 0
        : v[(i * v.length / length).floor().clamp(0, v.length - 1)];
    return List.generate(
      length,
      (i) => value(a, i) + (value(b, i) - value(a, i)) * t,
    );
  }

  @override
  void didUpdateWidget(SpeedGraph old) {
    super.didUpdateWidget(old);
    if (!listEquals(_down, widget.down) || !listEquals(_up, widget.up)) {
      _fromDown = blend(_fromDown, _down, _motion.value);
      _fromUp = blend(_fromUp, _up, _motion.value);
      _down = List.of(widget.down);
      _up = List.of(widget.up);
      if (fxEnabled(context)) {
        _motion.forward(from: 0);
      } else {
        _motion.value = 1;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _motion.value = 1;
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _motion,
          builder: (_, _) => CustomPaint(
            painter: _GraphPainter(
              blend(
                _fromDown,
                _down,
                Curves.easeOutCubic.transform(_motion.value),
              ),
              blend(_fromUp, _up, Curves.easeOutCubic.transform(_motion.value)),
              context.pal.good,
              context.accent,
            ),
          ),
        ),
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter(this.down, this.up, this.c1, this.c2);
  final List<double> down, up;
  final Color c1, c2;

  @override
  void paint(Canvas c, Size s) {
    final maxV = math.max(1.0, [...down, ...up].fold<double>(0, math.max));
    void draw(List<double> v, Color col) {
      if (v.length < 2) return;
      final path = Path();
      final dx = s.width / (v.length - 1);
      for (var i = 0; i < v.length; i++) {
        final x = i * dx;
        final y = s.height - (v[i] / maxV) * (s.height - 6) - 2;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          final px = (i - 1) * dx;
          final py = s.height - (v[i - 1] / maxV) * (s.height - 6) - 2;
          path.cubicTo(px + dx / 2, py, x - dx / 2, y, x, y);
        }
      }
      final fill = Path.from(path)
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close();
      c.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [col.withOpacity(.32), col.withOpacity(0)],
          ).createShader(Offset.zero & s),
      );
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = col,
      );
    }

    draw(down, c1);
    draw(up, c2);
  }

  @override
  bool shouldRepaint(covariant _GraphPainter o) => true;
}
