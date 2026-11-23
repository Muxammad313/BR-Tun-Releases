import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../core/l10n.dart';
import '../fx/fx.dart';

Future<void> showAppearancePicker(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * .85,
          maxWidth: 640,
        ),
        decoration: BoxDecoration(
          color: Color.alphaBlend(ctx.pal.card, ctx.pal.bgBottom),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: ctx.pal.cardBorder),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: ctx.pal.muted.withValues(alpha: .4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 20),
              const AppearanceChooser(),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Готово'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

class AppearanceChooser extends StatelessWidget {
  const AppearanceChooser({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsStore>();
    final p = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(context, 'ob_theme'),
          style: const TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            letterSpacing: -.6,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Чистый свет. Глубокий графит. Твой серебряный акцент.',
          style: TextStyle(color: p.muted, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: _Preview(
                mode: AppThemeMode.light,
                label: tr(context, 't_light'),
                selected: s.themeMode == AppThemeMode.light,
                onTap: () => s.setTheme(AppThemeMode.light),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _Preview(
                mode: AppThemeMode.dark,
                label: tr(context, 't_dark'),
                selected:
                    s.themeMode == AppThemeMode.dark ||
                    s.themeMode == AppThemeMode.darkBlue,
                onTap: () => s.setTheme(AppThemeMode.dark),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FilterChip(
          selected: s.themeMode == AppThemeMode.system,
          onSelected: (_) => s.setTheme(AppThemeMode.system),
          avatar: Icon(Icons.brightness_auto_outlined, color: p.text, size: 17),
          label: Text(tr(context, 't_system')),
        ),
        const SizedBox(height: 22),
        Text(
          tr(context, 'accent'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final a in accents)
              Semantics(
                button: true,
                selected: s.accentId == a.id,
                label: a.id,
                child: Pressable(
                  kind: PressKind.soft,
                  onTap: () => s.setAccent(a.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 170),
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.lerp(a.color, Colors.white, .3)!,
                          a.color,
                          Color.lerp(a.color, Colors.black, .12)!,
                        ],
                      ),
                      border: Border.all(
                        color: s.accentId == a.id ? p.text : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 130),
                      child: s.accentId == a.id
                          ? Icon(
                              Icons.check_rounded,
                              key: const ValueKey('check'),
                              color: onAccentOf(a.color),
                              size: 21,
                            )
                          : const SizedBox(key: ValueKey('empty')),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Preview extends StatefulWidget {
  const _Preview({
    required this.mode,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final AppThemeMode mode;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    final light = widget.mode == AppThemeMode.light;
    final ink = light ? const Color(0xFF202226) : const Color(0xFFF0F1F3);
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: Pressable(
        kind: PressKind.scale,
        onTap: widget.onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: widget.selected
                      ? context.pal.text
                      : context.pal.cardBorder,
                  width: widget.selected ? 2 : 1,
                ),
              ),
              child: AspectRatio(
                aspectRatio: .92,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: light
                          ? const [Color(0xFFFFFFFF), Color(0xFFE3E5E8)]
                          : const [Color(0xFF303135), Color(0xFF090A0C)],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 6,
                        decoration: BoxDecoration(
                          color: ink,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        width: 28,
                        height: 4,
                        decoration: BoxDecoration(
                          color: ink.withValues(alpha: .3),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 220),
                            scale: hover ? 1.08 : 1,
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFFF4F5F6),
                                    Color(0xFFA7ADB7),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: .2),
                                    blurRadius: 12,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.power_settings_new_rounded,
                                color: Color(0xFF30343A),
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        height: 11,
                        decoration: BoxDecoration(
                          color: context.accent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.selected) ...[
                  Icon(
                    Icons.check_circle_rounded,
                    size: 15,
                    color: context.pal.text,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  widget.label,
                  style: TextStyle(
                    color: widget.selected
                        ? context.pal.text
                        : context.pal.muted,
                    fontSize: 13,
                    fontWeight: widget.selected
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
