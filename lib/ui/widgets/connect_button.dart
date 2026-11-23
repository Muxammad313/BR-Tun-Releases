import 'dart:math' as math;
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../vpn/engine.dart';
import '../fx/fx.dart';
import 'animated_stopwatch.dart';

String formatUptime(Duration d) =>
    '${d.inHours.toString().padLeft(2, '0')}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Machined chrome: brief tactile press, charging arc, lit rim and retracting exit.
class ConnectButton extends StatefulWidget {
  const ConnectButton({
    super.key,
    required this.status,
    required this.uptime,
    required this.onTap,
    this.size = 280,
  });
  final VpnStatus status;
  final Duration uptime;
  final VoidCallback onTap;
  final double size;
  @override
  State<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends State<ConnectButton>
    with TickerProviderStateMixin {
  late final _charge = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 340),
  );
  late final _orbit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  bool _down = false, _hover = false;
  bool get _busy =>
      widget.status == VpnStatus.connecting ||
      widget.status == VpnStatus.disconnecting ||
      widget.status == VpnStatus.reconnecting;
  bool get _on => widget.status == VpnStatus.connected;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ConnectButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (!fxEnabled(context)) {
      _charge.value = _on ? 1 : 0;
      _orbit.stop();
      _breath.stop();
      return;
    }
    if (_on) {
      _charge.forward();
      if (!_breath.isAnimating) _breath.repeat();
    } else {
      _charge.reverse();
      _breath.stop();
    }
    if (_busy) {
      if (!_orbit.isAnimating) _orbit.repeat();
    } else {
      _orbit.stop();
    }
  }

  @override
  void dispose() {
    _charge.dispose();
    _orbit.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final size = widget.size;
    final face = Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onHighlightChanged: (v) => setState(() => _down = v),
        onTap: _busy
            ? null
            : () {
                haptic(context);
                widget.onTap();
              },
        child: SizedBox(
          width: size * .59,
          height: size * .59,
          child: Center(
            child: AnimatedBuilder(
              animation: _charge,
              builder: (_, __) => CustomPaint(
                size: Size.square(size * .19),
                painter: _PowerPainter(_charge.value),
              ),
            ),
          ),
        ),
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: Listenable.merge([_charge, _orbit, _breath]),
                builder: (_, __) => CustomPaint(
                  painter: _ChromePainter(
                    level: Curves.easeOutCubic.transform(_charge.value),
                    orbit: _orbit.value,
                    breath: _breath.value,
                    busy: _busy,
                    disconnecting: widget.status == VpnStatus.disconnecting,
                    accent: context.accent,
                    light: Theme.of(context).brightness == Brightness.light,
                  ),
                ),
              ),
            ),
          ),
          MouseRegion(
            cursor: _busy
                ? SystemMouseCursors.progress
                : SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: AnimatedScale(
              scale: _down
                  ? 0.96
                  : _hover
                  ? 1.025
                  : 1,
              duration: const Duration(milliseconds: 130),
              curve: Curves.easeOutCubic,
              child: Semantics(
                button: true,
                enabled: !_busy,
                label: _on ? 'Отключиться' : 'Подключиться',
                child: face,
              ),
            ),
          ),
          if (widget.status != VpnStatus.reconnecting)
            Positioned(
              bottom: 0,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: _on
                    ? AnimatedStopwatch(
                        key: const ValueKey('session-clock'),
                        elapsed: widget.uptime,
                      )
                    : Text(
                        _busy
                            ? (widget.status == VpnStatus.disconnecting
                                  ? 'ОТКЛЮЧАЕМ'
                                  : 'ПОДКЛЮЧАЕМ')
                            : 'НАЖМИ ДЛЯ ПОДКЛЮЧЕНИЯ',
                        key: ValueKey(widget.status),
                        style: TextStyle(
                          color: p.muted,
                          fontSize: _on ? 14 : 10,
                          letterSpacing: _on ? 2 : 1.8,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PowerPainter extends CustomPainter {
  _PowerPainter(this.level);
  final double level;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Color.lerp(
        const Color(0xFF383C42),
        const Color(0xFF111316),
        level,
      )!
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .08
      ..strokeCap = StrokeCap.round;
    c.drawArc(
      Rect.fromCircle(center: s.center(Offset.zero), radius: s.width * .36),
      -math.pi * .27,
      math.pi * 1.54,
      false,
      p,
    );
    c.drawLine(
      Offset(s.width * .5, s.height * .08),
      Offset(s.width * .5, s.height * .48),
      p,
    );
  }

  @override
  bool shouldRepaint(_PowerPainter old) => old.level != level;
}

class _ChromePainter extends CustomPainter {
  _ChromePainter({
    required this.level,
    required this.orbit,
    required this.breath,
    required this.busy,
    required this.disconnecting,
    required this.accent,
    required this.light,
  });
  final double level, orbit, breath;
  final bool busy, disconnecting, light;
  final Color accent;
  @override
  void paint(Canvas c, Size s) {
    final ctr = s.center(Offset(0, -s.height * .025));
    final r = s.width * .305;
    final halo = r * 1.65;
    c.drawCircle(
      ctr,
      halo,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(
              alpha:
                  .08 + level * (.09 + .025 * math.sin(breath * 2 * math.pi)),
            ),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: ctr, radius: halo)),
    );
    for (var i = 0; i < 3; i++) {
      c.drawCircle(
        ctr,
        r + 14 + i * 12,
        Paint()
          ..color = (light ? Colors.black : Colors.white).withValues(
            alpha: .035 + i * .015,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = .7,
      );
    }
    final rect = Rect.fromCircle(center: ctr, radius: r);
    c.drawCircle(
      ctr + const Offset(0, 12),
      r,
      Paint()
        ..color = Colors.black.withValues(alpha: light ? 0.12 : .6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    c.drawCircle(
      ctr,
      r + 3,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFEEEEEF),
            Color(0xFF34363C),
            Color(0xFF9DA1A8),
            Color(0xFF383B40),
            Color(0xFFEEEEEF),
          ],
          transform: GradientRotation(-.8),
        ).createShader(rect),
    );
    c.drawCircle(
      ctr,
      r,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-.4, -1),
          end: const Alignment(.4, 1),
          colors: level > .5
              ? const [Color(0xFFFFFFFF), Color(0xFFE9EBEF), Color(0xFFC0C4CC)]
              : const [Color(0xFFE5E7EB), Color(0xFFB6BBC3), Color(0xFF8E949E)],
          stops: const [0, .45, 1],
        ).createShader(rect),
    );
    c.drawCircle(
      ctr,
      r - 5,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x99FFFFFF), Color(0x00FFFFFF), Color(0x55000000)],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );
    final ring = Rect.fromCircle(center: ctr, radius: r + 15);
    final progress = busy ? 0.68 : level;
    if (progress > 0) {
      final start = busy
          ? (disconnecting ? -1 : 1) * orbit * math.pi * 2
          : -math.pi / 2;
      c.drawArc(
        ring,
        start,
        math.pi * 2 * progress,
        false,
        Paint()
          ..color = accent.withValues(alpha: .75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = busy ? 2.8 : 1.8
          ..strokeCap = StrokeCap.round,
      );
      if (!busy)
        c.drawCircle(ctr + Offset(0, -r - 15), 2.5, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(_ChromePainter old) =>
      old.level != level ||
      old.orbit != orbit ||
      old.breath != breath ||
      old.busy != busy ||
      old.disconnecting != disconnecting ||
      old.accent != accent ||
      old.light != light;
}
