import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/settings.dart';

/// Библиотека анимаций BR Tun. Всё нарисовано кодом (без картинок и файлов),
/// поэтому ничего не грузится и не лагает. Полный список — в «Настройки → Галерея анимаций».
///
///  • FxKind        — 63 эффекта появления (FxIn)
///  • FxLoopKind    — 24 непрерывных эффекта (FxLoop)
///  • PressKind     — 8 реакций на нажатие (Pressable)
///  • FxTextKind    — 5 текстовых эффектов (+ счётчик FxCountUp)
///  • LoaderKind    — 6 индикаторов загрузки (FxLoader)
///  • StatusKind    — 3 «результата» (FxStatus: галочка, крестик, конфетти)
///  • BgKind        — 6 живых фонов (AmbientBg)
///  • AI            — 36 анимированных иконок (anim_icon.dart)
class Fx {
  static int get enter => FxKind.values.length;
  static int get loops => FxLoopKind.values.length;
  static int get press => PressKind.values.length;
  static int get text => FxTextKind.values.length + 1;
  static int get loaders => LoaderKind.values.length;
  static int get status => StatusKind.values.length;
  static int get backgrounds => BgKind.values.length;
  static int get effects =>
      enter + loops + press + text + loaders + status + backgrounds;
}

bool fxEnabled(BuildContext c) =>
    Provider.of<SettingsStore>(c, listen: false).fx &&
    !(MediaQuery.maybeOf(c)?.disableAnimations ?? false);

/// Лёгкая вибрация при нажатии (если включена в настройках).
void haptic(BuildContext c) {
  if (Provider.of<SettingsStore>(c, listen: false).haptics)
    HapticFeedback.selectionClick();
}

// ============================================================================
// 1. ПОЯВЛЕНИЕ (63 эффекта)
// ============================================================================

enum FxKind {
  // — затухание и сдвиги
  fade(),
  slideUp(dy: .3, fades: false),
  slideDown(dy: -.3, fades: false),
  slideLeft(dx: .3, fades: false),
  slideRight(dx: -.3, fades: false),
  slideUpFade(dy: .25),
  slideDownFade(dy: -.25),
  slideLeftFade(dx: .25),
  slideRightFade(dx: -.25),
  flyUp(dy: .9, curve: Curves.easeOutQuart),
  flyDown(dy: -.9, curve: Curves.easeOutQuart),
  flyLeft(dx: .9, curve: Curves.easeOutQuart),
  flyRight(dx: -.9, curve: Curves.easeOutQuart),
  // — масштаб
  zoomIn(s: .6),
  zoomOut(s: 1.4),
  zoomInSoft(s: .88),
  zoomOutSoft(s: 1.12),
  popIn(s: .4, curve: Curves.easeOutBack),
  bounceIn(s: .3, curve: Curves.bounceOut, ms: 700),
  elasticIn(s: .2, curve: Curves.elasticOut, ms: 900),
  grow(s: 0),
  // — пружина
  elasticUp(dy: .5, curve: Curves.elasticOut, ms: 900),
  elasticDown(dy: -.5, curve: Curves.elasticOut, ms: 900),
  elasticLeft(dx: .5, curve: Curves.elasticOut, ms: 900),
  elasticRight(dx: -.5, curve: Curves.elasticOut, ms: 900),
  dropIn(dy: -1.1, curve: Curves.bounceOut, ms: 800),
  riseIn(dy: 1.1, curve: Curves.bounceOut, ms: 800),
  bounceLeft(dx: 1, curve: Curves.bounceOut, ms: 800),
  bounceRight(dx: -1, curve: Curves.bounceOut, ms: 800),
  // — поворот
  rotateCw(r: -1.5708, s: .8),
  rotateCcw(r: 1.5708, s: .8),
  rotateHalf(r: 3.1416, s: .7),
  spiralIn(r: 6.2832, s: 0, ms: 700),
  spiralOut(r: -6.2832, s: 1.6, ms: 700),
  swirlLeft(r: 3.1416, dx: -.5, s: .6),
  swirlRight(r: -3.1416, dx: .5, s: .6),
  tumble(r: 4.7124, dy: .5, s: .5, ms: 700),
  // — объёмный поворот
  flipX(fx: 1.5708),
  flipY(fy: 1.5708),
  flipXBack(fx: -1.5708),
  flipYBack(fy: -1.5708),
  flipDiag(fx: 1.0472, fy: 1.0472),
  tiltIn(fx: .6, dy: .1),
  cardIn(fx: -.8, s: .9, curve: Curves.easeOutBack),
  // — размытие
  blurIn(blur: 14),
  blurZoom(blur: 10, s: 1.3),
  blurRise(blur: 8, dy: .2),
  blurSlide(blur: 8, dx: -.2),
  // — перекос
  skewLeft(skew: .5, dx: -.3),
  skewRight(skew: -.5, dx: .3),
  skewUp(skew: .4, dy: .3),
  // — шторки
  wipeRight(reveal: 1, fades: false),
  wipeLeft(reveal: 2, fades: false),
  curtainDown(reveal: 3, fades: false),
  curtainUp(reveal: 4, fades: false),
  wipeRightFade(reveal: 1),
  wipeRise(reveal: 4, dy: .2),
  // — комбинированные
  glideUp(dy: .2, s: .92, curve: Curves.easeOutQuart),
  floatIn(dy: .15, s: .96, curve: Curves.easeInOutCubic),
  snapIn(s: 1.12, curve: Curves.easeOutBack),
  rubber(s: .5, curve: Curves.elasticOut, ms: 900),
  launch(dy: 1.2, s: .5, curve: Curves.easeOutBack),
  whirl(r: 1.0472, s: .6, dx: -.2),
  shutter(reveal: 3, dy: -.1);

  const FxKind({
    this.dx = 0,
    this.dy = 0,
    this.s = 1,
    this.r = 0,
    this.fx = 0,
    this.fy = 0,
    this.blur = 0,
    this.skew = 0,
    this.fades = true,
    this.curve = Curves.easeOutCubic,
    this.reveal = 0,
    this.ms = 520,
  });

  final double dx, dy, s, r, fx, fy, blur, skew;
  final bool fades;
  final Curve curve;
  final int reveal; // 0 — нет, 1 → вправо, 2 ← влево, 3 ↓ вниз, 4 ↑ вверх
  final int ms;
}

class _RevealClipper extends CustomClipper<Rect> {
  _RevealClipper(this.mode, double t) : t = t.clamp(0.0, 1.0);
  final int mode;
  final double t;

  @override
  Rect getClip(Size s) => switch (mode) {
    1 => Rect.fromLTWH(0, 0, s.width * t, s.height),
    2 => Rect.fromLTWH(s.width * (1 - t), 0, s.width * t, s.height),
    3 => Rect.fromLTWH(0, 0, s.width, s.height * t),
    _ => Rect.fromLTWH(0, s.height * (1 - t), s.width, s.height * t),
  };

  @override
  bool shouldReclip(covariant _RevealClipper old) =>
      old.t != t || old.mode != mode;
}

Widget _applyEnter(FxKind k, double t, Widget child) {
  final u = 1 - t;
  Widget w = child;
  if (k.blur > 0) {
    final sg = math.max(0.0, k.blur * u);
    w = ImageFiltered(
      enabled: sg > 0.05,
      imageFilter: ImageFilter.blur(sigmaX: sg + 0.001, sigmaY: sg + 0.001),
      child: w,
    );
  }
  if (k.reveal != 0)
    w = ClipRect(clipper: _RevealClipper(k.reveal, t), child: w);
  final m = Matrix4.identity()..setEntry(3, 2, 0.0012);
  if (k.fx != 0) m.rotateX(k.fx * u);
  if (k.fy != 0) m.rotateY(k.fy * u);
  if (k.r != 0) m.rotateZ(k.r * u);
  if (k.skew != 0) m.setEntry(0, 1, k.skew * u);
  final sc = math.max(0.0001, k.s + (1 - k.s) * t);
  m.scale(sc, sc, 1.0);
  w = Transform(alignment: Alignment.center, transform: m, child: w);
  if (k.dx != 0 || k.dy != 0)
    w = FractionalTranslation(
      translation: Offset(k.dx * u, k.dy * u),
      child: w,
    );
  if (k.fades) w = Opacity(opacity: t.clamp(0.0, 1.0), child: w);
  return w;
}

/// Появление элемента одним из 63 эффектов. Пример: FxIn(kind: FxKind.popIn, delay: Duration(milliseconds: 120), child: …)
class FxIn extends StatefulWidget {
  const FxIn({
    super.key,
    required this.child,
    this.kind = FxKind.slideUpFade,
    this.delay = Duration.zero,
    this.duration,
    this.replayKey,
  });
  final Widget child;
  final FxKind kind;
  final Duration delay;
  final Duration? duration;
  final Object? replayKey;

  @override
  State<FxIn> createState() => _FxInState();
}

class _FxInState extends State<FxIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration ?? Duration(milliseconds: widget.kind.ms),
  );
  bool _started = false;
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!fxEnabled(context)) {
      _c.value = 1;
    } else if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _delay = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void didUpdateWidget(FxIn old) {
    super.didUpdateWidget(old);
    if (old.replayKey != widget.replayKey && fxEnabled(context))
      _c.forward(from: 0);
  }

  @override
  void dispose() {
    _delay?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => _applyEnter(
        widget.kind,
        widget.kind.curve.transform(_c.value.clamp(0.0, 1.0)),
        child!,
      ),
    );
  }
}

/// Появление элемента списка: сдвиг вверх + затухание, с задержкой по номеру.
class Appear extends StatelessWidget {
  const Appear({
    super.key,
    required this.index,
    required this.child,
    this.kind = FxKind.slideUpFade,
  });
  final int index;
  final Widget child;
  final FxKind kind;

  @override
  Widget build(BuildContext context) => FxIn(
    kind: kind,
    delay: Duration(milliseconds: math.min(index, 12) * 55),
    child: child,
  );
}

// ============================================================================
// 2. НЕПРЕРЫВНЫЕ ЭФФЕКТЫ (24)
// ============================================================================

enum FxLoopKind {
  pulse,
  breathe,
  float,
  bob,
  sway,
  swing,
  spinCw,
  spinCcw,
  wiggle,
  shakeX,
  shakeY,
  heartbeat,
  tada,
  jello,
  rubber,
  flash,
  flicker,
  wave,
  orbit,
  bounce,
  tilt,
  sparkle,
  drift,
  hover3d,
}

/// (сдвиг X, сдвиг Y, масштаб, поворот, прозрачность, наклон 3D)
typedef _LV = (double, double, double, double, double, double);

_LV _lv(FxLoopKind k, double t) {
  final a = 2 * math.pi * t;
  final s = math.sin(a);
  final c = math.cos(a);
  final bump = math.sin(math.pi * t); // 0 → 1 → 0
  return switch (k) {
    FxLoopKind.pulse => (0.0, 0.0, 1 + .07 * s, 0.0, 1.0, 0.0),
    FxLoopKind.breathe => (
      0.0,
      0.0,
      1 + .045 * s,
      0.0,
      .82 + .18 * (s + 1) / 2,
      0.0,
    ),
    FxLoopKind.float => (0.0, -.07 * s, 1.0, 0.0, 1.0, 0.0),
    FxLoopKind.bob => (0.0, -.12 * bump.abs(), 1.0, 0.0, 1.0, 0.0),
    FxLoopKind.sway => (.05 * s, 0.0, 1.0, .05 * s, 1.0, 0.0),
    FxLoopKind.swing => (0.0, 0.0, 1.0, .35 * s, 1.0, 0.0),
    FxLoopKind.spinCw => (0.0, 0.0, 1.0, a, 1.0, 0.0),
    FxLoopKind.spinCcw => (0.0, 0.0, 1.0, -a, 1.0, 0.0),
    FxLoopKind.wiggle => (
      0.0,
      0.0,
      1.0,
      .12 * math.sin(a * 3) * (t < .6 ? 1.0 : 0.0),
      1.0,
      0.0,
    ),
    FxLoopKind.shakeX => (
      .06 * math.sin(a * 4) * (t < .5 ? 1.0 : 0.0),
      0.0,
      1.0,
      0.0,
      1.0,
      0.0,
    ),
    FxLoopKind.shakeY => (
      0.0,
      .06 * math.sin(a * 4) * (t < .5 ? 1.0 : 0.0),
      1.0,
      0.0,
      1.0,
      0.0,
    ),
    FxLoopKind.heartbeat => (
      0.0,
      0.0,
      1 + .16 * (math.pow(math.sin(a * 2), 8) as double),
      0.0,
      1.0,
      0.0,
    ),
    FxLoopKind.tada => (
      0.0,
      0.0,
      1 + .12 * bump,
      .09 * math.sin(a * 5) * bump,
      1.0,
      0.0,
    ),
    FxLoopKind.jello => (
      0.0,
      0.0,
      1 + .06 * math.sin(a * 3) * (1 - t),
      .08 * math.sin(a * 3) * (1 - t),
      1.0,
      0.0,
    ),
    FxLoopKind.rubber => (
      0.0,
      0.0,
      1 + .1 * math.sin(a * 2) * (1 - t),
      0.0,
      1.0,
      0.0,
    ),
    FxLoopKind.flash => (0.0, 0.0, 1.0, 0.0, .45 + .55 * (c + 1) / 2, 0.0),
    FxLoopKind.flicker => (
      0.0,
      0.0,
      1.0,
      0.0,
      .7 + .3 * math.sin(a * 7).abs(),
      0.0,
    ),
    FxLoopKind.wave => (.035 * s, .035 * c, 1.0, .06 * s, 1.0, 0.0),
    FxLoopKind.orbit => (.07 * c, .07 * s, 1.0, 0.0, 1.0, 0.0),
    FxLoopKind.bounce => (0.0, -.2 * bump, 1 - .05 * bump, 0.0, 1.0, 0.0),
    FxLoopKind.tilt => (0.0, 0.0, 1.0, .08 * s, 1.0, 0.0),
    FxLoopKind.sparkle => (
      0.0,
      0.0,
      1 + .15 * bump,
      .5 * bump,
      .75 + .25 * bump,
      0.0,
    ),
    FxLoopKind.drift => (.1 * s, .03 * c, 1.0, 0.0, 1.0, 0.0),
    FxLoopKind.hover3d => (0.0, -.03 * s, 1.0, 0.0, 1.0, .25 * s),
  };
}

/// Бесконечная анимация элемента. 24 вида: пульс, дыхание, парение, качание, вращение, тряска, сердцебиение…
class FxLoop extends StatefulWidget {
  const FxLoop({
    super.key,
    required this.child,
    this.kind = FxLoopKind.pulse,
    this.duration = const Duration(milliseconds: 2200),
    this.enabled = true,
  });
  final Widget child;
  final FxLoopKind kind;
  final Duration duration;
  final bool enabled;

  @override
  State<FxLoop> createState() => _FxLoopState();
}

class _FxLoopState extends State<FxLoop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(FxLoop old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final on = widget.enabled && fxEnabled(context);
    if (on && !_c.isAnimating) {
      _c.repeat();
    } else if (!on) {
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
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        final (dx, dy, sc, rot, op, tilt) = _lv(widget.kind, _c.value);
        final m = Matrix4.identity()..setEntry(3, 2, 0.0012);
        if (tilt != 0) m.rotateX(tilt);
        m.rotateZ(rot);
        m.scale(sc, sc, 1.0);
        Widget w = Transform(
          alignment: Alignment.center,
          transform: m,
          child: child,
        );
        if (dx != 0 || dy != 0)
          w = FractionalTranslation(translation: Offset(dx, dy), child: w);
        if (op != 1) w = Opacity(opacity: op.clamp(0.0, 1.0), child: w);
        return w;
      },
    );
  }
}

// ============================================================================
// 3. РЕАКЦИЯ НА НАЖАТИЕ (8)
// ============================================================================

enum PressKind {
  scale(.93, .93, 0, 0),
  soft(.97, .97, 0, 0),
  squish(.94, 1.04, 0, 0),
  stretch(1.04, .94, 0, 0),
  sink(.97, .97, 0, 3),
  tilt(.95, .95, .04, 0),
  tiltBack(.95, .95, -.04, 0),
  pop(1.06, 1.06, 0, 0);

  const PressKind(this.sx, this.sy, this.rot, this.dy);
  final double sx, sy, rot, dy;
}

/// Обёртка с «живой» реакцией на нажатие (8 видов) и лёгкой вибрацией.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.kind = PressKind.scale,
    this.vibrate = true,
  });
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final PressKind kind;
  final bool vibrate;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _focused = false;
  void _activate() {
    if (widget.onTap != null) {
      if (widget.vibrate) haptic(context);
      widget.onTap!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.kind;
    final fxOn = fxEnabled(context);
    final m = (_down && fxOn)
        ? (Matrix4.identity()
            ..translate(0.0, k.dy)
            ..rotateZ(k.rot)
            ..scale(k.sx, k.sy, 1.0))
        : Matrix4.identity();
    return FocusableActionDetector(
      enabled: widget.onTap != null,
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _activate();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap == null ? null : _activate,
        onLongPress: widget.onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOutCubic,
          transformAlignment: Alignment.center,
          transform: m,
          decoration: _focused
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary,
                    width: 2,
                  ),
                )
              : null,
          child: widget.child,
        ),
      ),
    );
  }
}

// ============================================================================
// 4. ТЕКСТ (5 + счётчик)
// ============================================================================

enum FxTextKind { typewriter, lettersFade, lettersWave, lettersRise, shimmer }

class FxText extends StatefulWidget {
  const FxText(
    this.text, {
    super.key,
    this.kind = FxTextKind.lettersRise,
    this.style,
    this.align = TextAlign.center,
    this.delay = Duration.zero,
  });
  final String text;
  final FxTextKind kind;
  final TextStyle? style;
  final TextAlign align;
  final Duration delay;

  @override
  State<FxText> createState() => _FxTextState();
}

class _FxTextState extends State<FxText> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: switch (widget.kind) {
        FxTextKind.shimmer => 2600,
        FxTextKind.typewriter => 35 * widget.text.length + 200,
        _ => 90 * widget.text.length + 500,
      },
    ),
  );
  bool _started = false;
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!fxEnabled(context)) {
      _c.value = 1;
      return;
    }
    _delay = Timer(widget.delay, () {
      if (!mounted) return;
      widget.kind == FxTextKind.shimmer ? _c.repeat() : _c.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? DefaultTextStyle.of(context).style;
    final text = widget.text;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        switch (widget.kind) {
          case FxTextKind.typewriter:
            final n = (text.length * _c.value).round();
            return Text(
              text.substring(0, n) + (n < text.length ? '▍' : ''),
              textAlign: widget.align,
              style: style,
            );
          case FxTextKind.shimmer:
            return ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment(-1.6 + 3.2 * _c.value, 0),
                end: Alignment(-0.6 + 3.2 * _c.value, 0),
                colors: [
                  style.color ?? Colors.white,
                  Colors.white,
                  style.color ?? Colors.white,
                ],
                stops: const [0.0, 0.5, 1.0],
              ).createShader(r),
              child: Text(text, textAlign: widget.align, style: style),
            );
          default:
            final words = text.split(' ');
            final starts = <int>[];
            var run = 0;
            for (final w in words) {
              starts.add(run);
              run += w.length + 1;
            }
            final total = text.length.toDouble();
            return Wrap(
              alignment: widget.align == TextAlign.center
                  ? WrapAlignment.center
                  : WrapAlignment.start,
              spacing: style.fontSize == null ? 6 : style.fontSize! * .28,
              children: [
                for (var wi = 0; wi < words.length; wi++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var li = 0; li < words[wi].length; li++)
                        Builder(
                          builder: (_) {
                            final local =
                                ((_c.value * (total + 6) - (starts[wi] + li)) /
                                        6)
                                    .clamp(0.0, 1.0);
                            final e = Curves.easeOutCubic.transform(local);
                            final dy = switch (widget.kind) {
                              FxTextKind.lettersRise => 14 * (1 - e),
                              FxTextKind.lettersWave =>
                                -10 * math.sin(math.pi * local),
                              _ => 0.0,
                            };
                            return Opacity(
                              opacity: e,
                              child: Transform.translate(
                                offset: Offset(0, dy),
                                child: Text(words[wi][li], style: style),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
              ],
            );
        }
      },
    );
  }
}

/// Плавный счётчик чисел: 0 → value.
class FxCountUp extends StatelessWidget {
  const FxCountUp({
    super.key,
    required this.value,
    this.style,
    this.format,
    this.duration = const Duration(milliseconds: 900),
  });
  final double value;
  final TextStyle? style;
  final String Function(double)? format;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: fxEnabled(context) ? duration : Duration.zero,
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(
        format != null ? format!(v) : v.toStringAsFixed(0),
        style: (style ?? const TextStyle()).copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

// ============================================================================
// 5. ИНДИКАТОРЫ ЗАГРУЗКИ (6)
// ============================================================================

enum LoaderKind { arc, dots, bars, orbit, pulse, ripple }

class FxLoader extends StatefulWidget {
  const FxLoader({
    super.key,
    this.kind = LoaderKind.arc,
    this.size = 32,
    this.color,
  });
  final LoaderKind kind;
  final double size;
  final Color? color;

  @override
  State<FxLoader> createState() => _FxLoaderState();
}

class _FxLoaderState extends State<FxLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final col = widget.color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) =>
            CustomPaint(painter: _LoaderPainter(widget.kind, _c.value, col)),
      ),
    );
  }
}

class _LoaderPainter extends CustomPainter {
  _LoaderPainter(this.kind, this.t, this.color);
  final LoaderKind kind;
  final double t;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final ctr = s.center(Offset.zero);
    final r = s.width / 2;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s.width * .1
      ..color = color;
    final fill = Paint()..color = color;
    switch (kind) {
      case LoaderKind.arc:
        final rect = Rect.fromCircle(center: ctr, radius: r * .8);
        c.drawArc(
          rect,
          t * 2 * math.pi,
          math.pi * (0.5 + 0.9 * math.sin(math.pi * t)),
          false,
          line,
        );
      case LoaderKind.dots:
        for (var i = 0; i < 3; i++) {
          final ph = (t - i * .15) % 1.0;
          final y = -r * .55 * math.sin(math.pi * ph).clamp(0.0, 1.0);
          c.drawCircle(
            Offset(ctr.dx + (i - 1) * r * .6, ctr.dy + y + r * .25),
            r * .17,
            fill,
          );
        }
      case LoaderKind.bars:
        for (var i = 0; i < 4; i++) {
          final h =
              r *
              (.35 + .6 * (0.5 + 0.5 * math.sin(2 * math.pi * (t + i * .2))));
          final x = ctr.dx + (i - 1.5) * r * .42;
          c.drawLine(
            Offset(x, ctr.dy - h / 2),
            Offset(x, ctr.dy + h / 2),
            line,
          );
        }
      case LoaderKind.orbit:
        for (var i = 0; i < 5; i++) {
          final a = 2 * math.pi * (t - i * .045);
          c.drawCircle(
            ctr + Offset(math.cos(a), math.sin(a)) * r * .75,
            r * (.2 - i * .03),
            Paint()..color = color.withOpacity(1 - i * .18),
          );
        }
      case LoaderKind.pulse:
        c.drawCircle(
          ctr,
          r * (.2 + .75 * t),
          Paint()..color = color.withOpacity((1 - t) * .8),
        );
        c.drawCircle(ctr, r * .2, fill);
      case LoaderKind.ripple:
        for (var i = 0; i < 2; i++) {
          final k = (t + i * .5) % 1.0;
          c.drawCircle(
            ctr,
            r * (.15 + .8 * k),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = s.width * .06
              ..color = color.withOpacity(1 - k),
          );
        }
    }
  }

  @override
  bool shouldRepaint(covariant _LoaderPainter o) =>
      o.t != t || o.kind != kind || o.color != color;
}

// ============================================================================
// 6. РЕЗУЛЬТАТ: галочка, крестик, конфетти (3)
// ============================================================================

enum StatusKind { check, cross, confetti }

class FxStatus extends StatefulWidget {
  const FxStatus({
    super.key,
    this.kind = StatusKind.check,
    this.size = 72,
    this.color,
  });
  final StatusKind kind;
  final double size;
  final Color? color;

  @override
  State<FxStatus> createState() => _FxStatusState();
}

class _FxStatusState extends State<FxStatus>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: widget.kind == StatusKind.confetti ? 1100 : 620,
    ),
  )..forward();
  final _rnd = math.Random(7);
  late final List<List<double>> _bits = List.generate(
    36,
    (_) => [
      _rnd.nextDouble() * 2 * math.pi,
      .4 + _rnd.nextDouble() * .6,
      _rnd.nextDouble(),
      _rnd.nextDouble() * 6,
    ],
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!fxEnabled(context)) {
      _c.stop();
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final col =
        widget.color ??
        (widget.kind == StatusKind.cross
            ? const Color(0xFFF87171)
            : Theme.of(context).colorScheme.primary);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          painter: _StatusPainter(
            widget.kind,
            Curves.easeOutCubic.transform(_c.value),
            col,
            _bits,
          ),
        ),
      ),
    );
  }
}

class _StatusPainter extends CustomPainter {
  _StatusPainter(this.kind, this.t, this.color, this.bits);
  final StatusKind kind;
  final double t;
  final Color color;
  final List<List<double>> bits;

  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 24;
    c.scale(k);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    if (kind == StatusKind.confetti) {
      for (final b in bits) {
        final d = 3 + 10 * b[1] * t;
        final pos = Offset(
          12 + math.cos(b[0]) * d,
          12 + math.sin(b[0]) * d + 6 * t * t * b[2],
        );
        final f = Paint()
          ..color = Color.lerp(
            color,
            Colors.white,
            b[2] * .4,
          )!.withValues(alpha: (1 - t).clamp(0.0, 1.0));
        c.save();
        c.translate(pos.dx, pos.dy);
        c.rotate(b[3] * t * 4);
        c.drawRect(
          Rect.fromCenter(center: Offset.zero, width: .9, height: .5),
          f,
        );
        c.restore();
      }
      return;
    }
    c.drawCircle(
      const Offset(12, 12),
      10.2 * (.6 + .4 * t),
      p..color = color.withOpacity(.35 + .65 * t),
    );
    p.color = color;
    final path = kind == StatusKind.check
        ? (Path()
            ..moveTo(7, 12.5)
            ..lineTo(10.6, 16)
            ..lineTo(17, 8.5))
        : (Path()
            ..moveTo(8, 8)
            ..lineTo(16, 16)
            ..moveTo(16, 8)
            ..lineTo(8, 16));
    for (final m in path.computeMetrics()) {
      c.drawPath(
        m.extractPath(0, m.length * ((t - .25) / .75).clamp(0.0, 1.0)),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StatusPainter o) =>
      o.t != t || o.color != color || o.kind != kind;
}

// ============================================================================
// 7. ЖИВЫЕ ФОНЫ (6)
// ============================================================================

enum BgKind { aurora, particles, stars, rings, waves, grid }

class AmbientBg extends StatefulWidget {
  const AmbientBg({
    super.key,
    this.kind = BgKind.aurora,
    this.color,
    this.intensity = 1,
  });
  final BgKind kind;
  final Color? color;
  final double intensity;

  @override
  State<AmbientBg> createState() => _AmbientBgState();
}

class _AmbientBgState extends State<AmbientBg>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();
  final _rnd = math.Random(11);
  late final List<List<double>> _pts = List.generate(
    70,
    (_) => [
      _rnd.nextDouble(),
      _rnd.nextDouble(),
      .4 + _rnd.nextDouble() * 1.6,
      _rnd.nextDouble(),
    ],
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final col = widget.color ?? Theme.of(context).colorScheme.primary;
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(
            size: Size.infinite,
            painter: _BgPainter(
              widget.kind,
              _c.value,
              col,
              _pts,
              widget.intensity,
            ),
          ),
        ),
      ),
    );
  }
}

class _BgPainter extends CustomPainter {
  _BgPainter(this.kind, this.t, this.color, this.pts, this.k);
  final BgKind kind;
  final double t, k;
  final Color color;
  final List<List<double>> pts;

  @override
  void paint(Canvas c, Size s) {
    final a = 2 * math.pi * t;
    switch (kind) {
      case BgKind.aurora:
        void blob(Offset o, double r, Color col, double op) {
          c.drawCircle(
            o,
            r,
            Paint()
              ..shader = RadialGradient(
                colors: [col.withOpacity(op * k), col.withOpacity(0)],
              ).createShader(Rect.fromCircle(center: o, radius: r)),
          );
        }
        blob(
          Offset(
            s.width * (.25 + .12 * math.sin(a)),
            s.height * (.18 + .06 * math.cos(a)),
          ),
          s.width * .75,
          color,
          .20,
        );
        blob(
          Offset(
            s.width * (.8 + .1 * math.cos(a * 2)),
            s.height * (.55 + .08 * math.sin(a)),
          ),
          s.width * .65,
          Colors.white,
          .07,
        );
        blob(
          Offset(
            s.width * (.3 + .1 * math.sin(a * 3)),
            s.height * (.95 + .03 * math.cos(a)),
          ),
          s.width * .7,
          color,
          .12,
        );
      case BgKind.particles:
        for (final p in pts) {
          final y = (p[1] - t * (.3 + p[3] * .5)) % 1.0;
          c.drawCircle(
            Offset(
              s.width * ((p[0] + .02 * math.sin(a * 2 + p[3] * 6)) % 1.0),
              s.height * y,
            ),
            p[2],
            Paint()
              ..color = Colors.white.withOpacity(
                (.08 + .22 * p[3]) * k * math.sin(math.pi * y),
              ),
          );
        }
      case BgKind.stars:
        for (final p in pts) {
          final tw = .5 + .5 * math.sin(a * 6 + p[3] * 12);
          c.drawCircle(
            Offset(s.width * p[0], s.height * p[1]),
            p[2] * .7,
            Paint()..color = Colors.white.withOpacity((.15 + .6 * tw) * k * .6),
          );
        }
      case BgKind.rings:
        for (var i = 0; i < 4; i++) {
          final r = ((t * 4 + i) % 4) / 4;
          c.drawCircle(
            Offset(s.width / 2, s.height * .82),
            s.width * (.1 + .9 * r),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = color.withOpacity((1 - r) * .28 * k),
          );
        }
      case BgKind.waves:
        for (var w = 0; w < 3; w++) {
          final path = Path()..moveTo(0, s.height);
          for (double x = 0; x <= s.width; x += 8) {
            path.lineTo(
              x,
              s.height * (.82 + w * .04) +
                  12 *
                      math.sin(
                        x / s.width * 2 * math.pi * (1 + w * .4) + a * (1 + w),
                      ),
            );
          }
          path
            ..lineTo(s.width, s.height)
            ..close();
          c.drawPath(
            path,
            Paint()..color = color.withOpacity((.10 - w * .025) * k),
          );
        }
      case BgKind.grid:
        final g = Paint()
          ..strokeWidth = .6
          ..color = Colors.white.withOpacity(.06 * k);
        for (var i = 0; i <= 12; i++) {
          c.drawLine(
            Offset(s.width * i / 12, 0),
            Offset(s.width * i / 12, s.height),
            g,
          );
        }
        for (var i = 0; i <= 24; i++) {
          c.drawLine(
            Offset(0, s.height * i / 24),
            Offset(s.width, s.height * i / 24),
            g,
          );
        }
        final y = s.height * t;
        c.drawRect(
          Rect.fromLTWH(0, y - 40, s.width, 80),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withOpacity(0),
                color.withOpacity(.12 * k),
                color.withOpacity(0),
              ],
            ).createShader(Rect.fromLTWH(0, y - 40, s.width, 80)),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _BgPainter o) =>
      o.t != t || o.kind != kind || o.color != color;
}
