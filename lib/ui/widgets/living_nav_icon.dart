import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../fx/fx.dart';

class LivingNavIcon extends StatefulWidget {
  const LivingNavIcon({
    super.key,
    required this.folder,
    required this.active,
    required this.color,
  });
  final bool folder, active;
  final Color color;
  @override
  State<LivingNavIcon> createState() => _LivingNavIconState();
}

class _LivingNavIconState extends State<LivingNavIcon>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  void sync() {
    if (widget.active && fxEnabled(context)) {
      if (!_motion.isAnimating) _motion.repeat();
    } else {
      _motion.stop();
      _motion.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(LivingNavIcon old) {
    super.didUpdateWidget(old);
    sync();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 25,
    child: AnimatedBuilder(
      animation: _motion,
      builder: (_, __) => CustomPaint(
        painter: _LivingPainter(widget.folder, widget.color, _motion.value),
      ),
    ),
  );
}

class _LivingPainter extends CustomPainter {
  _LivingPainter(this.folder, this.color, this.time);
  final bool folder;
  final Color color;
  final double time;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 28, size.height / 28);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final open = math.pow(math.sin(time * math.pi), 2).toDouble();
    if (folder) {
      canvas.drawPath(
        Path()
          ..moveTo(3, 22)
          ..lineTo(3, 7)
          ..lineTo(11, 7)
          ..lineTo(14, 10)
          ..lineTo(25, 10)
          ..lineTo(25, 22),
        p,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(8, 12 - open * 3, 12, 9),
          const Radius.circular(1),
        ),
        Paint()..color = color.withValues(alpha: .15),
      );
      canvas.drawLine(
        Offset(10, 15 - open * 3),
        Offset(18, 15 - open * 3),
        p..strokeWidth = 1,
      );
      p.strokeWidth = 1.8;
      canvas.drawPath(
        Path()
          ..moveTo(3, 22)
          ..lineTo(6 - open, 14 - open)
          ..lineTo(26, 14 - open)
          ..lineTo(23, 22)
          ..close(),
        p,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(2, 13)
          ..lineTo(14, 3)
          ..lineTo(26, 13)
          ..moveTo(6, 11)
          ..lineTo(6, 24)
          ..lineTo(22, 24)
          ..lineTo(22, 11),
        p,
      );
      canvas.drawPath(
        Path()
          ..moveTo(11, 24)
          ..lineTo(11, 15)
          ..lineTo(17 - open * 4, 15 + open)
          ..lineTo(17 - open * 4, 24)
          ..close(),
        p,
      );
      canvas.drawCircle(
        Offset(18, 10),
        1.6,
        Paint()..color = color.withValues(alpha: .2 + .8 * open),
      );
    }
  }

  @override
  bool shouldRepaint(_LivingPainter old) =>
      old.time != time || old.color != color || old.folder != folder;
}
