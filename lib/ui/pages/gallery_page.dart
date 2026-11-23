import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../fx/anim_icon.dart';
import '../fx/fx.dart';
import '../widgets/glass_card.dart';

/// Галерея всех анимаций приложения. Нажмите на плитку, чтобы проиграть эффект ещё раз.
class GalleryPage extends StatelessWidget {
  const GalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget section(String title, int count, List<Widget> tiles) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 22, 6, 10),
          child: Text(
            '$title · $count',
            style: TextStyle(
              color: p.muted,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
        ),
        Wrap(spacing: 10, runSpacing: 10, children: tiles),
      ],
    );

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBg(kind: BgKind.aurora)),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const AnimIcon(AI.close, size: 26),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        tr(context, 'gallery'),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                FxIn(
                  kind: FxKind.popIn,
                  child: GlassCard(
                    child: Row(
                      children: [
                        FxCountUp(
                          value: (Fx.effects + AI.values.length).toDouble(),
                          style: TextStyle(
                            fontSize: 46,
                            fontWeight: FontWeight.w900,
                            color: context.accent,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            '${Fx.effects} ${tr(context, 'effects_word')} + ${AI.values.length} ${tr(context, 'icons_word')}\n${tr(context, 'gallery_hint')}',
                            style: TextStyle(color: p.muted, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                section(tr(context, 'g_enter'), Fx.enter, [
                  for (final k in FxKind.values) _Tile(k.name, _EnterDemo(k)),
                ]),
                section(tr(context, 'g_loops'), Fx.loops, [
                  for (final k in FxLoopKind.values)
                    _Tile(k.name, FxLoop(kind: k, child: _Chip())),
                ]),
                section(tr(context, 'g_press'), Fx.press, [
                  for (final k in PressKind.values)
                    _Tile(
                      k.name,
                      Pressable(
                        kind: k,
                        vibrate: false,
                        onTap: () {},
                        child: _Chip(),
                      ),
                    ),
                ]),
                section(tr(context, 'g_text'), Fx.text, [
                  for (final k in FxTextKind.values)
                    _Tile(
                      k.name,
                      FxText(
                        'BR Tun',
                        kind: k,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      wide: true,
                    ),
                  _Tile(
                    'countUp',
                    const FxCountUp(
                      value: 1280,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ]),
                section(tr(context, 'g_loaders'), Fx.loaders, [
                  for (final k in LoaderKind.values)
                    _Tile(k.name, FxLoader(kind: k, size: 38)),
                ]),
                section(tr(context, 'g_status'), Fx.status, [
                  for (final k in StatusKind.values)
                    _Tile(k.name, _StatusDemo(k)),
                ]),
                section(tr(context, 'g_bg'), Fx.backgrounds, [
                  for (final k in BgKind.values)
                    _Tile(
                      k.name,
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 90,
                          height: 46,
                          child: AmbientBg(kind: k, intensity: 1.6),
                        ),
                      ),
                    ),
                ]),
                section(tr(context, 'g_icons'), AI.values.length, [
                  for (final k in AI.values)
                    _Tile(
                      k.name,
                      AnimIcon(
                        k,
                        size: 34,
                        color: context.accent,
                        loop: k != AI.globe,
                      ),
                    ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(11),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(context.accent, Colors.white, .35)!,
          context.accent,
          Color.lerp(context.accent, Colors.black, .3)!,
        ],
      ),
    ),
  );
}

class _EnterDemo extends StatefulWidget {
  const _EnterDemo(this.kind);
  final FxKind kind;

  @override
  State<_EnterDemo> createState() => _EnterDemoState();
}

class _EnterDemoState extends State<_EnterDemo> {
  int _n = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _n++),
    child: FxIn(
      kind: widget.kind,
      replayKey: _n,
      delay: const Duration(milliseconds: 150),
      child: _Chip(),
    ),
  );
}

class _StatusDemo extends StatefulWidget {
  const _StatusDemo(this.kind);
  final StatusKind kind;

  @override
  State<_StatusDemo> createState() => _StatusDemoState();
}

class _StatusDemoState extends State<_StatusDemo> {
  int _n = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _n++),
    child: FxStatus(key: ValueKey(_n), kind: widget.kind, size: 46),
  );
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.child, {this.wide = false});
  final String label;
  final Widget child;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final w = (MediaQuery.sizeOf(context).width - 32 - 20) / 3;
    return SizedBox(
      width: wide ? w * 1.5 : w,
      child: GlassCard(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
        child: Column(
          children: [
            SizedBox(height: 50, child: Center(child: child)),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: context.pal.muted),
            ),
          ],
        ),
      ),
    );
  }
}
