import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../fx/fx.dart';
import 'brand_mark.dart';
import 'brand_scene_stub.dart'
    if (dart.library.io) 'brand_scene_io.dart'
    if (dart.library.js_interop) 'brand_scene_web.dart'
    as scene;

/// The website emblem: outline reveal, silver body, slow orbital motion.
class CinematicBrand extends StatefulWidget {
  const CinematicBrand({super.key, this.size = 260});
  final double size;
  @override
  State<CinematicBrand> createState() => _CinematicBrandState();
}

class _CinematicBrandState extends State<CinematicBrand>
    with TickerProviderStateMixin {
  late final _intro = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.size < 80 ? 600 : 2400),
  );
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );
  Offset _pointer = Offset.zero;
  void point(Offset local) {
    if (!fxEnabled(context)) return;
    setState(
      () => _pointer = Offset(
        (local.dx / widget.size - .5).clamp(-.5, .5) * 2,
        (local.dy / widget.size - .5).clamp(-.5, .5) * 2,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.size >= 120 && scene.supported3D) {
      _intro.value = 1;
      _idle.stop();
    } else if (fxEnabled(context)) {
      if (_intro.value == 0) _intro.forward();
      if (!_idle.isAnimating) _idle.repeat();
    } else {
      _intro.value = 1;
      _idle.stop();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Semantics(
      image: true,
      label: 'BR Tun',
      child: MouseRegion(
        onHover: (event) => point(event.localPosition),
        onExit: (_) => setState(() => _pointer = Offset.zero),
        child: GestureDetector(
          onPanUpdate: (event) => point(event.localPosition),
          onPanEnd: (_) => setState(() => _pointer = Offset.zero),
          child: RepaintBoundary(
            child: SizedBox.square(
              dimension: widget.size,
              child: AnimatedBuilder(
                animation: Listenable.merge([_intro, _idle]),
                builder: (_, __) => AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  transformAlignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0015)
                    ..rotateX(-_pointer.dy * .12)
                    ..rotateY(_pointer.dx * .18),
                  child: CustomPaint(
                    painter: _SilverScene(_intro.value, _idle.value, _pointer),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return widget.size >= 120
        ? scene.brandScene(widget.size, fxEnabled(context), fallback)
        : fallback;
  }
}

class _SilverScene extends CustomPainter {
  _SilverScene(this.reveal, this.time, this.pointer);
  final Offset pointer;
  final double reveal, time;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.translate(0, math.sin(time * math.pi * 2) * size.height * .018);
    c.scale(size.width / 640, size.height / 640);
    final shapes = BrandOutlinePainter.paths(),
        bounds = const Rect.fromLTWH(100, 90, 450, 450);
    final silver = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xff40464e),
        Color(0xffd6dde2),
        Color(0xfffcffff),
        Color(0xff747c85),
        Color(0xff252a30),
        Color(0xfff4f7f9),
        Color(0xff717b83),
      ],
      stops: [0, .2, .32, .43, .63, .77, 1],
    ).createShader(bounds);
    final edge = const LinearGradient(
      colors: [
        Color(0xfff6f8ff),
        Color(0xff3c454f),
        Color(0xffafb8c0),
        Color(0xffeff4f6),
      ],
      stops: [0, .45, .7, 1],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(bounds);
    final plate = const LinearGradient(
      colors: [
        Color(0xff4b525a),
        Color(0xff161a20),
        Color(0xff0b0e11),
        Color(0xff343b43),
      ],
      stops: [0, .3, .65, 1],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(bounds);
    final shield = shapes[0];
    c.saveLayer(
      const Rect.fromLTWH(0, 0, 640, 640),
      Paint()..color = Colors.white.withValues(alpha: reveal),
    );
    c.save();
    c.translate(320, 310);
    c.rotate(-28 * math.pi / 180);
    c.drawOval(
      const Rect.fromLTRB(-284, -82, 284, 82),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xff778b9d).withValues(alpha: .25),
    );
    c.restore();
    c.save();
    c.translate(8, 11);
    c.drawPath(shield, Paint()..color = const Color(0xff050607));
    c.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..color = const Color(0xff242a31),
    );
    c.restore();
    c.drawPath(shield, Paint()..shader = plate);
    c.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..shader = edge,
    );
    c.save();
    c.translate(320, 309);
    c.scale(.91);
    c.translate(-320, -309);
    c.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xff9aa5ad).withValues(alpha: .2),
    );
    c.restore();
    final trace = (reveal / .62).clamp(0.0, 1.0);
    for (final metric in shield.computeMetrics())
      c.drawPath(
        metric.extractPath(0, metric.length * trace),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xfff5fbff),
      );
    c.save();
    c.translate(0, math.sin(time * math.pi * 2) * 8);
    c.saveLayer(
      bounds,
      Paint()
        ..color = Colors.white.withValues(
          alpha: ((reveal - .24) / .6).clamp(0.0, 1.0),
        ),
    );
    c.save();
    c.translate(3, 6);
    c.drawPath(shapes[1], Paint()..color = const Color(0xff06080b));
    c.drawPath(
      shapes[1],
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0xff20252b),
    );
    c.restore();
    c.drawPath(shapes[1], Paint()..shader = silver);
    c.drawPath(
      shapes[1],
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6
        ..color = const Color(0xffd3dce2),
    );
    c.restore();
    c.restore();
    c.save();
    c.clipPath(shield);
    c.drawCircle(
      Offset(290 + pointer.dx * 45, 180 + pointer.dy * 30),
      150,
      Paint()
        ..shader =
            RadialGradient(
              colors: [Colors.white.withValues(alpha: .17), Colors.transparent],
            ).createShader(
              Rect.fromCircle(
                center: Offset(290 + pointer.dx * 45, 180 + pointer.dy * 30),
                radius: 150,
              ),
            ),
    );
    c.restore();
    c.save();
    c.translate(320, 310);
    c.rotate(math.sin(time * math.pi * 2) * .14);
    c.translate(-320, -310);
    for (final metric in shapes[2].computeMetrics()) {
      final part = metric.extractPath(
        0,
        metric.length * ((reveal - .4) / .6).clamp(0.0, 1.0),
      );
      c.drawPath(
        part,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 19
          ..color = const Color(0xff07090b),
      );
      c.drawPath(
        part,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..shader = silver,
      );
      c.drawPath(
        part,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xfff4faff),
      );
    }
    c.restore();
    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(_SilverScene old) =>
      old.reveal != reveal || old.time != time || old.pointer != pointer;
}
