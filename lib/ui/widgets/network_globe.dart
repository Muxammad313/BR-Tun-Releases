import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A lightweight procedural globe: no images, network requests or fake servers.
class NetworkGlobe extends StatefulWidget {
  const NetworkGlobe({super.key, this.active = false, this.animate = true});
  final bool active, animate;
  @override
  State<NetworkGlobe> createState() => _NetworkGlobeState();
}

class _NetworkGlobeState extends State<NetworkGlobe>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  );
  @override
  void initState() {
    super.initState();
    if (widget.animate) _clock.repeat();
  }

  @override
  void didUpdateWidget(NetworkGlobe old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_clock.isAnimating) _clock.repeat();
    if (!widget.animate) _clock.stop();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _clock,
      builder: (_, __) => CustomPaint(
        painter: _GlobePainter(_clock.value, widget.active),
        size: const Size(420, 340),
      ),
    ),
  );
}

class _GlobePainter extends CustomPainter {
  _GlobePainter(this.t, this.active);
  final double t;
  final bool active;
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width * .36, size.height * .43);
    final violet = active ? const Color(0xFF52E0C5) : const Color(0xFF997CFF);
    canvas.drawCircle(
      c,
      r * 1.25,
      Paint()
        ..shader = RadialGradient(
          colors: [violet.withValues(alpha: .13), Colors.transparent],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.25)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.5, -.5),
          colors: [Color(0xFF252C4D), Color(0xFF11182E), Color(0xFF090E1C)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    final grid = Paint()
      ..color = violet.withValues(alpha: .14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
    for (var i = -3; i <= 3; i++) {
      final y = r * i / 4;
      final w = math.sqrt(r * r - y * y);
      canvas.drawOval(
        Rect.fromCenter(
          center: c + Offset(0, y),
          width: w * 2,
          height: r * .24,
        ),
        grid,
      );
    }
    for (var i = 0; i < 9; i++) {
      final a = i * math.pi / 9 + t * math.pi * 2;
      canvas.drawOval(
        Rect.fromCenter(
          center: c,
          width: (math.cos(a) * r * 2).abs(),
          height: r * 2,
        ),
        grid,
      );
    }
    // Land-like dot field, deterministic and clipped on the globe surface.
    for (var lat = -75; lat <= 75; lat += 5) {
      for (var lon = -180; lon < 180; lon += 5) {
        final phi = lat * math.pi / 180;
        final theta = lon * math.pi / 180 + t * math.pi * 2;
        final z = math.cos(phi) * math.cos(theta);
        final land =
            math.sin(lon * .075 + math.cos(lat * .04) * 2) +
            math.cos(lat * .13 + lon * .025);
        if (z < 0 || land < .1) continue;
        final pos =
            c + Offset(math.cos(phi) * math.sin(theta) * r, -math.sin(phi) * r);
        canvas.drawCircle(
          pos,
          1.15 + z * .65,
          Paint()..color = violet.withValues(alpha: .12 + z * .5),
        );
      }
    }
    canvas.restore();
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = violet.withValues(alpha: .35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    for (var i = 0; i < 3; i++) {
      final rect = Rect.fromCenter(
        center: c,
        width: r * 2.6,
        height: r * (.7 + i * .21),
      );
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(-.45 + i * .4);
      canvas.translate(-c.dx, -c.dy);
      canvas.drawOval(
        rect,
        Paint()
          ..color = violet.withValues(alpha: .15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8,
      );
      final a = t * math.pi * 2 * (i + 1) + i * 2;
      final dot =
          c +
          Offset(math.cos(a) * rect.width / 2, math.sin(a) * rect.height / 2);
      canvas.drawCircle(dot, 8, Paint()..color = violet.withValues(alpha: .12));
      canvas.drawCircle(
        dot,
        3,
        Paint()..color = i == 1 ? const Color(0xFF56DDCA) : violet,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GlobePainter old) => old.t != t || old.active != active;
}
