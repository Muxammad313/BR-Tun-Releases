import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'fx.dart';
import 'chrome_earth.dart';

/// 36 анимированных иконок, нарисованных кодом (без картинок): каждая оживает по-своему.
/// В покое иконка стоит «как обычная», анимация проигрывается при [active] (например, выбранная вкладка)
/// или бесконечно при [loop].
enum AI {
  home,
  layers,
  folder,
  logs,
  gear,
  plus,
  bell,
  check,
  globe,
  bolt,
  shield,
  cloud,
  gauge,
  info,
  send,
  search,
  pause,
  play,
  copy,
  trash,
  qr,
  file,
  sliders,
  bookmark,
  link,
  power,
  palette,
  chat,
  star,
  signal,
  clock,
  arrowDown,
  arrowUp,
  server,
  close,
  refresh,
  backup,
  restore,
}

/// Action and rest are separate: a check is readable, not a 4 Hz flash.
Duration iconActionDuration(AI icon, [Duration? requested]) {
  if (requested != null) return requested;
  return Duration(
    milliseconds: switch (icon) {
      AI.check => 620,
      AI.shield => 680,
      AI.bell => 1850,
      AI.cloud || AI.clock || AI.layers || AI.gauge => 1110,
      AI.refresh => 1520,
      AI.sliders || AI.server => 1480,
      AI.globe => 24000,
      AI.folder => 1500,
      AI.home => 1200,
      AI.backup || AI.restore => 1650,
      _ => 1140,
    },
  );
}

double iconCycleProgress(double cycle, Duration action, {int restMs = 850}) =>
    ((cycle * (action.inMilliseconds + restMs)) / action.inMilliseconds)
        .clamp(0.0, 1.0)
        .toDouble();

class AnimIcon extends StatefulWidget {
  const AnimIcon(
    this.icon, {
    super.key,
    this.size = 24,
    this.color,
    this.active = false,
    this.loop = false,
    this.duration,
    this.stroke = 1.9,
    this.replayKey,
  });
  final AI icon;
  final double size;
  final Color? color;
  final bool active; // при переходе false → true проигрывается один раз
  final bool loop; // бесконечно
  final Duration? duration;
  final double stroke;
  final Object? replayKey; // сменили значение — анимация проигрывается снова

  @override
  State<AnimIcon> createState() => _AnimIconState();
}

class _AnimIconState extends State<AnimIcon>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  bool get _loop => widget.loop || widget.icon == AI.globe || _hovered;
  Duration get _action => iconActionDuration(widget.icon, widget.duration);
  Duration get _period => _loop && widget.icon != AI.globe
      ? _action + const Duration(milliseconds: 850)
      : _action;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _period,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(initial: true);
  }

  @override
  void didUpdateWidget(AnimIcon old) {
    super.didUpdateWidget(old);
    _c.duration = _period;
    if (!fxEnabled(context)) {
      _c.stop();
      _c.value = 1;
      return;
    }
    if (_loop && !_c.isAnimating) _c.repeat();
    if (old.loop != widget.loop) {
      _sync(initial: false);
    } else if (!widget.loop &&
        fxEnabled(context) &&
        ((!old.active && widget.active) || old.replayKey != widget.replayKey)) {
      _c.forward(from: 0);
    }
  }

  void _sync({required bool initial}) {
    if (_loop && fxEnabled(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      if (_c.isAnimating) _c.stop();
      if (!fxEnabled(context)) _c.value = 1;
      if (initial && widget.active && fxEnabled(context)) _c.forward(from: 0);
      if (!widget.loop && !_c.isAnimating) _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final col = widget.color ?? IconTheme.of(context).color ?? Colors.white;
    return MouseRegion(
      onEnter: (_) {
        if (widget.icon == AI.globe && fxEnabled(context)) {
          setState(() => _hovered = true);
          _c.duration = _period;
          if (!_c.isAnimating) _c.repeat();
        }
      },
      onExit: (_) {
        if (widget.icon == AI.globe) {
          setState(() => _hovered = false);
          _sync(initial: false);
        }
      },
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(
            painter: _IconPainter(
              widget.icon,
              fxEnabled(context)
                  ? widget.icon == AI.globe
                        ? _c.value
                        : Curves.easeInOutSine.transform(
                            _loop
                                ? iconCycleProgress(_c.value, _action)
                                : _c.value,
                          )
                  : 1,
              col,
              widget.stroke,
            ),
          ),
        ),
      ),
    );
  }
}

void _trim(Canvas c, Path path, Paint p, double to) {
  for (final m in path.computeMetrics()) {
    c.drawPath(m.extractPath(0, m.length * to.clamp(0.0, 1.0)), p);
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon, this.t, this.color, this.sw);
  final AI icon;
  final double t, sw;
  final Color color;

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 24);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final f = Paint()
      ..style = PaintingStyle.fill
      ..color = color;
    final b = math.sin(math.pi * t.clamp(0.0, 1.0)); // 0 → 1 → 0
    final tau = 2 * math.pi;
    double seq(int i, double span) =>
        math.sin(math.pi * ((t * 1.5 - i * span).clamp(0.0, 1.0)));

    switch (icon) {
      case AI.home:
        c.translate(0, -.6 * b);
        c.drawPath(
          Path()
            ..moveTo(3.5, 10.5)
            ..lineTo(12, 3.8)
            ..lineTo(20.5, 10.5),
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(5.5, 9.2)
            ..lineTo(5.5, 19.6)
            ..lineTo(18.5, 19.6)
            ..lineTo(18.5, 9.2),
          p,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(10, 13.5, 4, 6.1),
            const Radius.circular(.7),
          ),
          p,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(8, 9, 2.5, 2.5),
            const Radius.circular(.5),
          ),
          Paint()..color = color.withValues(alpha: .18 + .35 * b),
        );
      case AI.layers:
        final sep = 2.6 * b;
        c.drawPath(
          Path()
            ..moveTo(12, 3.5 - sep * .6)
            ..lineTo(21, 8 - sep * .6)
            ..lineTo(12, 12.5 - sep * .6)
            ..lineTo(3, 8 - sep * .6)
            ..close(),
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(3, 12.2)
            ..lineTo(12, 16.7)
            ..lineTo(21, 12.2),
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(3, 16.2 + sep * .8)
            ..lineTo(12, 20.7 + sep * .8)
            ..lineTo(21, 16.2 + sep * .8),
          p,
        );
      case AI.folder:
        c.drawPath(
          Path()
            ..moveTo(3.5, 18.8)
            ..lineTo(3.5, 6)
            ..quadraticBezierTo(3.5, 4.8, 5, 4.8)
            ..lineTo(9, 4.8)
            ..lineTo(11.3, 7.3)
            ..lineTo(19, 7.3)
            ..quadraticBezierTo(20.5, 7.3, 20.5, 8.5)
            ..lineTo(20.5, 10),
          p,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(7, 8.4 - 2 * b, 10, 7),
            const Radius.circular(1),
          ),
          Paint()..color = color.withValues(alpha: .14),
        );
        c.drawPath(
          Path()
            ..moveTo(3.5, 19.2)
            ..lineTo(20, 19.2)
            ..quadraticBezierTo(20.8, 19.2, 21, 18.2)
            ..lineTo(22, 10.5 - b * .6)
            ..lineTo(5, 10.5 - b * .6)
            ..close(),
          p,
        );
      case AI.logs:
        for (var i = 0; i < 3; i++) {
          final y = 6.5 + 5.5 * i;
          final keep =
              1 - math.sin(math.pi * ((t * 1.3 - i * .15).clamp(0.0, 1.0)));
          c.drawCircle(Offset(4.5, y), .95, f);
          c.drawLine(Offset(8, y), Offset(8 + 12 * keep, y), p);
        }
      case AI.gear:
        c.translate(12, 12);
        c.rotate(math.pi / 3 * Curves.easeOutCubic.transform(t));
        final gear = Path();
        for (var i = 0; i < 48; i++) {
          final a = i * math.pi / 24;
          final radius = (i % 6 == 0 || i % 6 == 5) ? 7.1 : 9.1;
          final point = Offset(math.cos(a) * radius, math.sin(a) * radius);
          if (i == 0) {
            gear.moveTo(point.dx, point.dy);
          } else {
            gear.lineTo(point.dx, point.dy);
          }
        }
        gear.close();
        c.drawPath(gear, p..strokeWidth = 1.6);
        c.drawCircle(Offset.zero, 3.0, p);
      case AI.plus:
        c.translate(12, 12);
        c.rotate(math.pi / 2 * Curves.easeInOutBack.transform(t));
        c.scale(1 + .12 * b);
        c.drawLine(const Offset(-7, 0), const Offset(7, 0), p);
        c.drawLine(const Offset(0, -7), const Offset(0, 7), p);
      case AI.bell:
        c.translate(12, 3.5);
        c.rotate(math.sin(t * math.pi * 4) * math.sin(t * math.pi) * .24);
        c.translate(-12, -3.5);
        c.drawPath(
          Path()
            ..moveTo(6, 16.5)
            ..cubicTo(6, 16.5, 7, 14.5, 7, 10)
            ..cubicTo(7, 6.5, 9.2, 4.5, 12, 4.5)
            ..cubicTo(14.8, 4.5, 17, 6.5, 17, 10)
            ..cubicTo(17, 14.5, 18, 16.5, 18, 16.5)
            ..close(),
          p,
        );
        c.drawLine(const Offset(4.8, 16.5), const Offset(19.2, 16.5), p);
        c.drawArc(
          Rect.fromCenter(
            center: const Offset(12, 19.3),
            width: 4,
            height: 3.2,
          ),
          0,
          math.pi,
          false,
          p,
        );
      case AI.check:
        c.drawCircle(const Offset(12, 12), 9, p);
        _trim(
          c,
          Path()
            ..moveTo(7.5, 12.5)
            ..lineTo(10.7, 15.7)
            ..lineTo(16.5, 9),
          p,
          t,
        );
      case AI.globe:
        paintChromeEarth(c, const Rect.fromLTWH(1, 1, 22, 22), t);
      case AI.bolt:
        final path = Path()
          ..moveTo(13.2, 2.8)
          ..lineTo(5.5, 13.2)
          ..lineTo(11.2, 13.2)
          ..lineTo(10.4, 21.2)
          ..lineTo(18.5, 10.4)
          ..lineTo(12.6, 10.4)
          ..close();
        c.translate(12, 12);
        c.scale(1 + .18 * b);
        c.translate(-12, -12);
        if (b > .02)
          c.drawPath(
            path,
            Paint()
              ..color = color.withOpacity(.6 * b)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 * b + .1),
          );
        c.drawPath(path, p);
        c.drawPath(path, Paint()..color = color.withOpacity(.18));
      case AI.shield:
        c.drawPath(
          Path()
            ..moveTo(12, 3)
            ..lineTo(19.5, 6)
            ..lineTo(19.5, 11.5)
            ..cubicTo(19.5, 16, 16.5, 19.3, 12, 21)
            ..cubicTo(7.5, 19.3, 4.5, 16, 4.5, 11.5)
            ..lineTo(4.5, 6)
            ..close(),
          p,
        );
        _trim(
          c,
          Path()
            ..moveTo(8.6, 12)
            ..lineTo(11, 14.4)
            ..lineTo(15.6, 9.6),
          p,
          t,
        );
      case AI.cloud:
        c.drawPath(
          Path()
            ..moveTo(7, 18.5)
            ..cubicTo(4.2, 18.5, 3, 16.6, 3, 14.8)
            ..cubicTo(3, 12.8, 4.6, 11.4, 6.4, 11.3)
            ..cubicTo(6.9, 8.3, 9.1, 6.5, 11.8, 6.5)
            ..cubicTo(14.6, 6.5, 16.9, 8.4, 17.3, 11.1)
            ..cubicTo(19.4, 11.2, 21, 12.9, 21, 14.9)
            ..cubicTo(21, 17, 19.4, 18.5, 17.2, 18.5)
            ..close(),
          p,
        );
        c.save();
        c.translate(12, 14);
        c.rotate(tau * Curves.easeInOut.transform(t));
        c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: 2.8),
          0,
          4.4,
          false,
          p,
        );
        c.restore();
      case AI.gauge:
        c.drawArc(
          Rect.fromCircle(center: const Offset(12, 14), radius: 8.5),
          math.pi * .85,
          math.pi * 1.3,
          false,
          p,
        );
        final a = math.pi * 1.5 + math.sin(t * tau) * 1.0;
        c.drawLine(
          const Offset(12, 14),
          Offset(12 + 6 * math.cos(a), 14 + 6 * math.sin(a)),
          p,
        );
        c.drawCircle(const Offset(12, 14), 1.4, f);
      case AI.info:
        c.drawCircle(const Offset(12, 12), 9, p);
        c.drawCircle(Offset(12, 8 - 1.5 * b), 1.1, f);
        c.drawLine(const Offset(12, 11.2), const Offset(12, 16.5), p);
      case AI.send:
        c.save();
        c.translate(1.1 * b, -1.1 * b);
        c.drawPath(
          Path()
            ..moveTo(20.5, 4)
            ..lineTo(3.5, 10.5)
            ..lineTo(10, 13.2)
            ..lineTo(12.7, 20)
            ..close(),
          p,
        );
        c.drawLine(const Offset(10, 13.2), const Offset(17.8, 6.7), p);
        c.restore();
        c.drawLine(
          const Offset(3.5, 16),
          const Offset(6, 16),
          Paint()
            ..color = color.withValues(alpha: .45 * b)
            ..strokeWidth = sw * .7
            ..strokeCap = StrokeCap.round,
        );
        c.drawLine(
          const Offset(4.5, 19),
          const Offset(7, 19),
          Paint()
            ..color = color.withValues(alpha: .3 * b)
            ..strokeWidth = sw * .7
            ..strokeCap = StrokeCap.round,
        );
      case AI.search:
        c.drawCircle(const Offset(10.4, 10.4), 6.4, p);
        c.drawLine(const Offset(15.1, 15.1), const Offset(20.5, 20.5), p);
        c.drawArc(
          const Rect.fromLTWH(6.9, 6.9, 7, 7),
          -math.pi * .8,
          math.pi * .4,
          false,
          Paint()
            ..color = color.withValues(alpha: .15 + .6 * b)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..strokeCap = StrokeCap.round,
        );
      case AI.pause:
        final h = 14 * (1 - .22 * b);
        c.drawLine(
          Offset(8.5, 12 - h / 2),
          Offset(8.5, 12 + h / 2),
          p..strokeWidth = sw * 1.5,
        );
        c.drawLine(Offset(15.5, 12 - h / 2), Offset(15.5, 12 + h / 2), p);
      case AI.play:
        c.translate(12, 12);
        c.scale(1 + .12 * b);
        c.translate(-12, -12);
        c.drawPath(
          Path()
            ..moveTo(8, 5.5)
            ..lineTo(18.5, 12)
            ..lineTo(8, 18.5)
            ..close(),
          p,
        );
      case AI.copy:
        c.drawPath(
          Path()
            ..moveTo(15, 5.5)
            ..lineTo(6.5, 5.5)
            ..quadraticBezierTo(5.5, 5.5, 5.5, 6.5)
            ..lineTo(5.5, 15),
          p,
        );
        c.translate(1.3 * b, 1.3 * b);
        c.drawRRect(
          RRect.fromLTRBR(9, 9, 20, 20, const Radius.circular(2.5)),
          p,
        );
      case AI.trash:
        c.drawPath(
          Path()
            ..moveTo(6.7, 8.5)
            ..lineTo(7.5, 19.2)
            ..quadraticBezierTo(7.6, 20, 8.6, 20)
            ..lineTo(15.4, 20)
            ..quadraticBezierTo(16.4, 20, 16.5, 19.2)
            ..lineTo(17.3, 8.5),
          p,
        );
        c.drawLine(
          const Offset(10, 11.5),
          const Offset(10, 16.8),
          p..strokeWidth = sw * .8,
        );
        c.drawLine(const Offset(14, 11.5), const Offset(14, 16.8), p);
        c.save();
        c.translate(5.2, 6.5);
        c.rotate(-.22 * b);
        c.translate(-5.2, -6.5);
        c.drawLine(
          const Offset(4.8, 6.5),
          const Offset(19.2, 6.5),
          p..strokeWidth = sw,
        );
        c.drawPath(
          Path()
            ..moveTo(9.4, 6.5)
            ..lineTo(9.4, 4.2)
            ..lineTo(14.6, 4.2)
            ..lineTo(14.6, 6.5),
          p,
        );
        c.restore();
      case AI.qr:
        for (final o in const [
          Offset(3.5, 3.5),
          Offset(14.5, 3.5),
          Offset(3.5, 14.5),
        ]) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(o.dx, o.dy, 6, 6),
              const Radius.circular(1.2),
            ),
            p,
          );
          c.drawRect(Rect.fromLTWH(o.dx + 2, o.dy + 2, 2, 2), f);
        }
        c.drawRect(const Rect.fromLTWH(14.5, 14.5, 2, 2), f);
        c.drawRect(const Rect.fromLTWH(18.5, 14.5, 2, 2), f);
        c.drawRect(const Rect.fromLTWH(14.5, 18.5, 2, 2), f);
        c.drawRect(const Rect.fromLTWH(18.5, 18.5, 2, 2), f);
        final y = 12 + 8 * math.sin(tau * t);
        c.drawLine(
          Offset(2, y),
          Offset(22, y),
          Paint()
            ..strokeWidth = 1.1
            ..strokeCap = StrokeCap.round
            ..color = color.withOpacity(.8 * b + .0),
        );
      case AI.file:
        c.drawPath(
          Path()
            ..moveTo(6, 3.5)
            ..lineTo(14, 3.5)
            ..lineTo(19, 8.5)
            ..lineTo(19, 20.5)
            ..lineTo(6, 20.5)
            ..close(),
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(14, 3.5)
            ..lineTo(14, 8.5)
            ..lineTo(19, 8.5),
          p,
        );
        for (var i = 0; i < 2; i++) {
          final keep =
              1 - math.sin(math.pi * ((t * 1.3 - i * .2).clamp(0.0, 1.0)));
          c.drawLine(
            Offset(9, 13 + 3.5 * i),
            Offset(9 + 7 * keep, 13 + 3.5 * i),
            p,
          );
        }
      case AI.sliders:
        for (var i = 0; i < 3; i++) {
          final y = 6 + 6 * i;
          final k = 3.5 * (math.sin(tau * t + i * 2.1) - math.sin(i * 2.1));
          c.drawLine(Offset(4, y.toDouble()), Offset(20, y.toDouble()), p);
          final x = 8.0 + i * 4 + k;
          c.drawCircle(Offset(x, y.toDouble()), 2.1, Paint()..color = color);
        }
      case AI.bookmark:
        c.translate(12, 3.5);
        c.rotate(math.sin(t * math.pi * 4) * (1 - t) * .35);
        c.translate(-12, -3.5);
        c.drawPath(
          Path()
            ..moveTo(7, 3.5)
            ..lineTo(17, 3.5)
            ..lineTo(17, 20.5)
            ..lineTo(12, 16.5)
            ..lineTo(7, 20.5)
            ..close(),
          p,
        );
      case AI.link:
        c.save();
        c.translate(-.65 * b, .65 * b);
        c.drawPath(
          Path()
            ..moveTo(9.2, 9.1)
            ..lineTo(12.3, 6)
            ..cubicTo(16.5, 1.8, 22.2, 7.5, 18, 11.7)
            ..lineTo(14.9, 14.8),
          p,
        );
        c.restore();
        c.save();
        c.translate(.65 * b, -.65 * b);
        c.drawPath(
          Path()
            ..moveTo(14.8, 14.9)
            ..lineTo(11.7, 18)
            ..cubicTo(7.5, 22.2, 1.8, 16.5, 6, 12.3)
            ..lineTo(9.1, 9.2),
          p,
        );
        c.restore();
        c.drawLine(const Offset(9, 15), const Offset(15, 9), p);
      case AI.power:
        final rect = Rect.fromCircle(center: const Offset(12, 13), radius: 7.5);
        c.drawArc(rect, -math.pi / 2 + .65, tau - 1.3, false, p);
        c.drawLine(Offset(12, 3.5 + 2 * b), const Offset(12, 11), p);
        if (b > .03)
          c.drawCircle(
            const Offset(12, 13),
            7.5 + 3 * b,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = color.withOpacity(.4 * (1 - b)),
          );
      case AI.palette:
        c.drawCircle(const Offset(12, 12), 9, p);
        const cols = [
          Color(0xFFEF4444),
          Color(0xFFF59E0B),
          Color(0xFF22C55E),
          Color(0xFF3B82F6),
        ];
        const pos = [
          Offset(8, 10),
          Offset(12, 7.4),
          Offset(16, 10),
          Offset(8.6, 15),
        ];
        for (var i = 0; i < 4; i++) {
          c.drawCircle(pos[i], 1.5 + .7 * seq(i, .2), Paint()..color = cols[i]);
        }
      case AI.chat:
        c.drawPath(
          Path()
            ..moveTo(7, 4.5)
            ..lineTo(17, 4.5)
            ..quadraticBezierTo(20.5, 4.5, 20.5, 8)
            ..lineTo(20.5, 13)
            ..quadraticBezierTo(20.5, 16.5, 17, 16.5)
            ..lineTo(11.5, 16.5)
            ..lineTo(7, 20)
            ..lineTo(7, 16.5)
            ..quadraticBezierTo(3.5, 16.5, 3.5, 13)
            ..lineTo(3.5, 8)
            ..quadraticBezierTo(3.5, 4.5, 7, 4.5)
            ..close(),
          p,
        );
        for (var i = 0; i < 3; i++) {
          final pulse = math.sin(math.pi * ((t * 1.5 - i * .18).clamp(0, 1)));
          c.drawCircle(
            Offset(8 + 4.0 * i, 10.5 - .65 * pulse),
            .85 + .12 * pulse,
            f,
          );
        }
      case AI.star:
        final path = Path();
        for (var i = 0; i < 10; i++) {
          final radius = i.isEven ? 7.8 : 3.7;
          final a = -math.pi / 2 + i * math.pi / 5;
          final point = Offset(
            11 + radius * math.cos(a),
            12 + radius * math.sin(a),
          );
          if (i == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        path.close();
        c.save();
        c.translate(11, 12);
        c.scale(1 + .045 * b);
        c.translate(-11, -12);
        c.drawPath(path, p);
        c.drawPath(
          path,
          Paint()..color = color.withValues(alpha: .06 + .12 * b),
        );
        c.restore();
        final spark = Paint()
          ..color = color.withValues(alpha: .2 + .8 * b)
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round;
        c.drawLine(const Offset(19.5, 3), const Offset(19.5, 6.5), spark);
        c.drawLine(const Offset(17.8, 4.8), const Offset(21.2, 4.8), spark);
      case AI.signal:
        c.drawCircle(const Offset(12, 19), 1.2, f);
        for (var i = 0; i < 3; i++) {
          final radius = 4.0 + i * 4.1;
          final wave = math.sin(math.pi * ((t * 1.6 - i * .2).clamp(0, 1)));
          c.drawArc(
            Rect.fromCircle(center: const Offset(12, 19), radius: radius),
            -math.pi * .8,
            math.pi * .6,
            false,
            p..color = color.withValues(alpha: .65 + .35 * wave),
          );
        }
      case AI.clock:
        c.drawCircle(const Offset(12, 12), 9, p);
        final a = tau * t;
        c.drawLine(
          const Offset(12, 12),
          Offset(12 + 6.4 * math.sin(a), 12 - 6.4 * math.cos(a)),
          p,
        );
        c.drawLine(const Offset(12, 12), const Offset(15.2, 13.6), p);
      case AI.arrowDown:
        c.translate(0, 2 * b);
        c.drawLine(const Offset(12, 4), const Offset(12, 19.5), p);
        c.drawPath(
          Path()
            ..moveTo(6.5, 14)
            ..lineTo(12, 19.5)
            ..lineTo(17.5, 14),
          p,
        );
      case AI.arrowUp:
        c.translate(0, -2 * b);
        c.drawLine(const Offset(12, 20), const Offset(12, 4.5), p);
        c.drawPath(
          Path()
            ..moveTo(6.5, 10)
            ..lineTo(12, 4.5)
            ..lineTo(17.5, 10),
          p,
        );
      case AI.server:
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 4.5, 16, 6.5),
            const Radius.circular(2),
          ),
          p,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 13, 16, 6.5),
            const Radius.circular(2),
          ),
          p,
        );
        c.drawCircle(
          const Offset(7.6, 7.75),
          1,
          Paint()
            ..color = color.withOpacity(.4 + .6 * math.sin(tau * t * 2).abs()),
        );
        c.drawCircle(
          const Offset(7.6, 16.25),
          1,
          Paint()
            ..color = color.withOpacity(.4 + .6 * math.cos(tau * t * 2).abs()),
        );
      case AI.close:
        _trim(
          c,
          Path()
            ..moveTo(6.5, 6.5)
            ..lineTo(17.5, 17.5),
          p,
          t * 2,
        );
        _trim(
          c,
          Path()
            ..moveTo(17.5, 6.5)
            ..lineTo(6.5, 17.5),
          p,
          t * 2 - 1,
        );
      case AI.backup:
      case AI.restore:
        final document = Path()
          ..moveTo(7, 4)
          ..lineTo(13, 4)
          ..lineTo(17, 8)
          ..lineTo(17, 18)
          ..lineTo(7, 18)
          ..close();
        c.save();
        c.translate(0, icon == AI.backup ? -1.5 * b : 1.5 * b);
        c.drawPath(document, p);
        c.drawPath(
          Path()
            ..moveTo(13, 4)
            ..lineTo(13, 8)
            ..lineTo(17, 8),
          p,
        );
        c.drawLine(
          const Offset(9.5, 11),
          const Offset(14, 11),
          p..strokeWidth = sw * .7,
        );
        c.drawLine(const Offset(9.5, 14), const Offset(13, 14), p);
        c.restore();
        c.drawPath(
          Path()
            ..moveTo(3.5, 17)
            ..lineTo(3.5, 21)
            ..lineTo(20.5, 21)
            ..lineTo(20.5, 17),
          p..strokeWidth = sw,
        );
        final arrowY = icon == AI.backup ? 15 - 7 * b : 8 + 7 * b;
        c.drawLine(Offset(20, arrowY), Offset(20, arrowY + 4), p);
        final direction = icon == AI.backup ? -1.0 : 1.0;
        final tip = icon == AI.backup ? arrowY : arrowY + 4;
        c.drawPath(
          Path()
            ..moveTo(18, tip - direction * 2)
            ..lineTo(20, tip)
            ..lineTo(22, tip - direction * 2),
          p,
        );
      case AI.refresh:
        c.save();
        c.translate(12, 12);
        c.rotate(.22 * b);
        c.translate(-12, -12);
        c.drawArc(
          const Rect.fromLTWH(4.5, 4.5, 15, 15),
          -math.pi * .93,
          math.pi * .73,
          false,
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(16.8, 3.8)
            ..lineTo(19.2, 7.4)
            ..lineTo(14.8, 7.5),
          p,
        );
        c.drawArc(
          const Rect.fromLTWH(4.5, 4.5, 15, 15),
          math.pi * .07,
          math.pi * .73,
          false,
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(7.2, 20.2)
            ..lineTo(4.8, 16.6)
            ..lineTo(9.2, 16.5),
          p,
        );
        c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _IconPainter o) =>
      o.t != t || o.icon != icon || o.color != color || o.sw != sw;
}
