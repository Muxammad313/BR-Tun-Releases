import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:flutter/physics.dart';

import '../../core/brand.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../fx/anim_icon.dart';
import '../fx/fx.dart';
import 'brand_mark.dart';
import 'living_nav_icon.dart';

const _items = <(AI, String)>[
  (AI.home, 'nav_home'),
  (AI.layers, 'nav_subs'),
  (AI.folder, 'nav_configs'),
  (AI.gear, 'nav_settings'),
  (AI.shield, 'nav_shop'),
];

/// Плавающая стеклянная «таблетка» навигации (телефон). Иконки оживают при выборе.
class FloatingNav extends StatefulWidget {
  const FloatingNav({super.key, required this.index, required this.onChanged});
  final int index;
  final ValueChanged<int> onChanged;
  @override
  State<FloatingNav> createState() => _FloatingNavState();
}

class _FloatingNavState extends State<FloatingNav>
    with SingleTickerProviderStateMixin {
  late final AnimationController _position = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
  );
  bool _dragging = false;
  double _stretch = 0;

  void _settle(int target, {double velocity = 0}) {
    if (!fxEnabled(context)) {
      _position.value = target.toDouble();
      return;
    }
    _position.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 300, damping: 30),
        _position.value,
        target.toDouble(),
        velocity,
      ),
    );
  }

  void _select(int target) {
    _settle(target);
    widget.onChanged(target);
  }

  @override
  void didUpdateWidget(FloatingNav old) {
    super.didUpdateWidget(old);
    // Timers and traffic updates rebuild the parent; they must not reset a lens in flight.
    if (!_dragging && old.index != widget.index) _settle(widget.index);
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal, motion = fxEnabled(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .24),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: CustomPaint(
              foregroundPainter: _GlassRim(),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.navBg.withValues(alpha: .08),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: .13),
                      Colors.white.withValues(alpha: .025),
                      Colors.white.withValues(alpha: .065),
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: SizedBox(
                    height: 58,
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final cell = box.maxWidth / _items.length;
                        double coordinate(double x) => (x / cell - .5).clamp(
                          0.0,
                          (_items.length - 1).toDouble(),
                        );
                        return GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onHorizontalDragStart: (d) {
                            _position.stop();
                            _position.value = coordinate(d.localPosition.dx);
                            setState(() {
                              _dragging = true;
                              _stretch = .45;
                            });
                          },
                          onHorizontalDragUpdate: (d) {
                            _position.value = coordinate(d.localPosition.dx);
                            setState(
                              () => _stretch = (.45 + d.delta.dx.abs() / 18)
                                  .clamp(0.0, 1.0),
                            );
                          },
                          onHorizontalDragEnd: (d) {
                            final target = _position.value.round().clamp(
                              0,
                              _items.length - 1,
                            );
                            setState(() {
                              _dragging = false;
                              _stretch = 0;
                            });
                            _settle(
                              target,
                              velocity: (d.primaryVelocity ?? 0) / cell,
                            );
                            widget.onChanged(target);
                          },
                          onHorizontalDragCancel: () {
                            setState(() {
                              _dragging = false;
                              _stretch = 0;
                            });
                            _settle(widget.index);
                          },
                          child: AnimatedBuilder(
                            animation: _position,
                            builder: (context, _) => Stack(
                              children: [
                                Positioned(
                                  left: (_position.value * cell).clamp(
                                    -3.0,
                                    box.maxWidth - cell + 3,
                                  ),
                                  width: cell,
                                  top: 0,
                                  bottom: 0,
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(end: motion ? _stretch : 0),
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOutCubic,
                                    builder: (context, t, child) =>
                                        Transform.scale(
                                          scaleX: 1 + t * .14,
                                          scaleY: 1 - t * .09,
                                          child: child,
                                        ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(32),
                                      child: BackdropFilter(
                                        filter: ui.ImageFilter.blur(
                                          sigmaX: 5,
                                          sigmaY: 5,
                                        ),
                                        child: CustomPaint(
                                          foregroundPainter: _GlassRim(
                                            lens: true,
                                          ),
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(32),
                                              gradient: LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                stops: const [0, .3, .65, 1],
                                                colors: [
                                                  Colors.white.withValues(
                                                    alpha: .30,
                                                  ),
                                                  Colors.white.withValues(
                                                    alpha: .07,
                                                  ),
                                                  Colors.white.withValues(
                                                    alpha: .035,
                                                  ),
                                                  Colors.white.withValues(
                                                    alpha: .19,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Row(
                                  children: [
                                    for (var i = 0; i < _items.length; i++)
                                      Expanded(
                                        child: Semantics(
                                          selected: i == widget.index,
                                          button: true,
                                          label: tr(context, _items[i].$2),
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              32,
                                            ),
                                            onTap: () => _select(i),
                                            child: SizedBox(
                                              height: 58,
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  _NavSymbol(
                                                    icon: _items[i].$1,
                                                    selected: i == widget.index,
                                                    color: i == widget.index
                                                        ? p.text
                                                        : p.muted,
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    tr(context, _items[i].$2),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: i == widget.index
                                                          ? p.text
                                                          : p.muted,
                                                      fontSize: 9.5,
                                                      fontWeight:
                                                          i == widget.index
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin optical highlights keep the content visible through both glass layers.
class _GlassRim extends CustomPainter {
  _GlassRim({this.lens = false});
  final bool lens;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(.7);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = lens ? 1.2 : 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, .25, .5, .75, 1],
        colors: [
          Colors.white.withValues(alpha: lens ? .75 : .5),
          Colors.white.withValues(alpha: .13),
          Colors.white.withValues(alpha: .025),
          Colors.white.withValues(alpha: .13),
          Colors.white.withValues(alpha: .45),
        ],
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(40)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_GlassRim old) => old.lens != lens;
}

class _NavSymbol extends StatelessWidget {
  const _NavSymbol({
    required this.icon,
    required this.selected,
    required this.color,
  });
  final AI icon;
  final bool selected;
  final Color color;
  @override
  Widget build(BuildContext context) {
    if (icon == AI.home || icon == AI.folder)
      return LivingNavIcon(
        folder: icon == AI.folder,
        active: selected,
        color: color,
      );
    if (icon != AI.gear)
      return AnimIcon(
        icon,
        size: 22,
        color: color,
        active: selected,
        loop: selected,
      );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: selected ? 1 : 0),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Transform.rotate(
        angle: (1 - v) * .18,
        child: Transform.scale(
          scale: 1 + v * .05,
          child: Icon(Icons.settings_outlined, size: 23, color: color),
        ),
      ),
    );
  }
}

/// Боковая панель для широких экранов (ТВ, планшет, компьютер).
class SideNav extends StatelessWidget {
  const SideNav({super.key, required this.index, required this.onChanged});
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final accent = context.accent;
    final on = context.onAccent;
    return Container(
      width: 218,
      margin: const EdgeInsets.fromLTRB(18, 20, 0, 20),
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
      decoration: BoxDecoration(
        color: p.navBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 22),
            child: Row(
              children: [
                const BrandMark(size: 40),
                const SizedBox(width: 12),
                Text(
                  kBrand,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < _items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Pressable(
                kind: PressKind.soft,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: i == index
                        ? LinearGradient(
                            colors: [
                              Color.lerp(accent, Colors.white, .3)!,
                              accent,
                            ],
                          )
                        : null,
                  ),
                  child: Row(
                    children: [
                      _NavSymbol(
                        icon: _items[i].$1,
                        color: i == index ? on : p.muted,
                        selected: i == index,
                      ),
                      const SizedBox(width: 14),
                      Text(
                        tr(context, _items[i].$2),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: i == index ? on : p.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 16, color: p.good),
                    const SizedBox(width: 8),
                    Text(
                      'Твой ключ. Твой выбор.',
                      style: TextStyle(
                        color: p.text,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'BR TUN  /  0.7.3',
                  style: TextStyle(
                    color: p.muted,
                    fontSize: 10,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
