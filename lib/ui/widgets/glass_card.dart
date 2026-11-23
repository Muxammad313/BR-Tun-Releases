import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../fx/anim_icon.dart';
import '../fx/fx.dart';

export '../fx/fx.dart'
    show
        Appear,
        FxIn,
        FxKind,
        FxLoop,
        FxLoopKind,
        Pressable,
        PressKind,
        FxText,
        FxTextKind,
        FxCountUp,
        FxLoader,
        LoaderKind,
        FxStatus,
        StatusKind,
        AmbientBg,
        BgKind;

/// Карточка в стиле «тёмный металл»: графитовое стекло, блик сверху, серебристая кромка.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.selected = false,
    this.radius = 24,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool selected;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final br = BorderRadius.circular(radius);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: br,
        color: p.card,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            p.shine.withOpacity(p.shine.opacity * .55),
            Colors.transparent,
            Colors.black.withOpacity(.10),
          ],
          stops: const [0, .5, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      foregroundDecoration: _Rim(br, selected ? context.accent : null, p.shine),
      child: ClipRRect(
        borderRadius: br,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Тонкая серебристая кромка: светлее сверху-слева, темнее снизу-справа.
class _Rim extends Decoration {
  const _Rim(this.radius, this.accent, this.shine);
  final BorderRadius radius;
  final Color? accent;
  final Color shine;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _RimPainter(radius, accent, shine);
}

class _RimPainter extends BoxPainter {
  _RimPainter(this.radius, this.accent, this.shine);
  final BorderRadius radius;
  final Color? accent;
  final Color shine;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final size = cfg.size;
    if (size == null) return;
    final rect = offset & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = accent != null ? 1.6 : 1.1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: accent != null
            ? [accent!, accent!.withOpacity(.4)]
            : [
                shine.withOpacity(.85),
                shine.withOpacity(.08),
                shine.withOpacity(.30),
              ],
        stops: accent != null ? null : const [0, .55, 1],
      ).createShader(rect);
    canvas.drawRRect(radius.toRRect(rect).deflate(.6), paint);
  }
}

/// Основная кнопка: «хромированная» заливка цветом акцента, блик и бегущий отсвет.
class MetalButton extends StatefulWidget {
  const MetalButton({
    super.key,
    required this.text,
    this.onPressed,
    this.icon,
    this.expand = true,
    this.height = 56,
    this.loading = false,
    this.fontSize = 17,
  });
  final String text;
  final VoidCallback? onPressed;
  final AI? icon;
  final bool expand;
  final double height;
  final bool loading;
  final double fontSize;

  @override
  State<MetalButton> createState() => _MetalButtonState();
}

class _MetalButtonState extends State<MetalButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (fxEnabled(context)) {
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
    final a = context.accent;
    final on = context.onAccent;
    final enabled = widget.onPressed != null && !widget.loading;
    final r = BorderRadius.circular(widget.height / 2);
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          FxLoader(kind: LoaderKind.arc, size: 24, color: on)
        else ...[
          if (widget.icon != null) ...[
            AnimIcon(
              widget.icon!,
              size: widget.fontSize + 5,
              color: on,
              loop: false,
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Text(
              widget.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: on,
                fontSize: widget.fontSize,
                fontWeight: FontWeight.w800,
                letterSpacing: .2,
              ),
            ),
          ),
        ],
      ],
    );
    return Opacity(
      opacity: enabled || widget.loading ? 1 : .5,
      child: Pressable(
        kind: PressKind.scale,
        onTap: enabled ? widget.onPressed : null,
        child: SizedBox(
          width: widget.expand ? double.infinity : null,
          height: widget.height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: r,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(a, Colors.white, .38)!,
                  a,
                  Color.lerp(a, Colors.black, .28)!,
                ],
                stops: const [0, .5, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: a.withOpacity(.35),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: r,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (_, __) =>
                          CustomPaint(painter: _GlossPainter(_c.value)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: label,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlossPainter extends CustomPainter {
  _GlossPainter(this.t);
  final double t;

  @override
  void paint(Canvas c, Size s) {
    // верхний «стеклянный» блик
    c.drawRect(
      Rect.fromLTWH(0, 0, s.width, s.height * .5),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withOpacity(.34),
            Colors.white.withOpacity(.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, s.width, s.height * .5)),
    );
    // бегущий отсвет
    final x = -s.width * .4 + s.width * 1.8 * t;
    final path = Path()
      ..moveTo(x, 0)
      ..lineTo(x + s.width * .16, 0)
      ..lineTo(x + s.width * .16 - s.height * .5, s.height)
      ..lineTo(x - s.height * .5, s.height)
      ..close();
    c.drawPath(
      path,
      Paint()
        ..color = Colors.white.withOpacity(.26)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
  }

  @override
  bool shouldRepaint(covariant _GlossPainter o) => o.t != t;
}
