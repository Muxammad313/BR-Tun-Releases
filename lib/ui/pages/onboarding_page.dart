import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../core/brand.dart';
import '../../core/l10n.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../fx/anim_icon.dart';
import '../fx/fx.dart';
import '../widgets/cinematic_brand.dart';
import '../widgets/glass_card.dart';
import '../widgets/appearance_picker.dart';

/// Первый запуск: приветствие → язык → оформление → уведомления → «Всё готово». Без входа и кодов.
/// Фон живой (звёзды и северное сияние), страницы плавно «уплывают», всё появляется с анимацией.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, this.preview = false});
  final bool preview;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pc = PageController();
  int _page = 0;
  static const _count = 5;

  void _go(int i) => _pc.animateToPage(
    i,
    duration: const Duration(milliseconds: 520),
    curve: Curves.easeOutCubic,
  );

  void _finish() {
    if (widget.preview) {
      Navigator.pop(context);
    } else {
      context.read<SettingsStore>().finishOnboarding();
    }
  }

  Future<void> _notifications() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await Permission.notification.request();
      } catch (_) {}
    }
    if (mounted) _go(4);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Widget _pageWidget(int i, Widget child) =>
      KeyedSubtree(key: ValueKey('p$i-${_page == i}'), child: child);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final accent = context.accent;
    Widget textBtn(String t, VoidCallback f) => Pressable(
      kind: PressKind.soft,
      onTap: f,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Text(
          t,
          style: TextStyle(
            color: accent,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBg(kind: BgKind.stars)),
          const Positioned.fill(child: AmbientBg(kind: BgKind.aurora)),
          SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 56,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: (_page == 0 || _page == 4) ? 0 : 1,
                      child: IgnorePointer(
                        ignoring: _page == 0 || _page == 4,
                        child: textBtn(tr(context, 'skip'), _finish),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: AnimatedBuilder(
                    animation: _pc,
                    builder: (_, child) => child!,
                    child: PageView(
                      controller: _pc,
                      onPageChanged: (i) => setState(() => _page = i),
                      children: [
                        _pageWidget(0, const _Welcome()),
                        _pageWidget(1, const _LanguagePage()),
                        _pageWidget(2, const _ThemePage()),
                        _pageWidget(
                          3,
                          _Info(
                            icon: AI.bell,
                            title: tr(context, 'ob_notif'),
                            text: tr(context, 'ob_notif_d'),
                          ),
                        ),
                        _pageWidget(
                          4,
                          _Info(
                            ready: true,
                            icon: AI.check,
                            title: tr(context, 'ob_ready'),
                            text: tr(context, 'ob_ready_d'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _count; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutBack,
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        height: 10,
                        width: i == _page ? 46 : 10,
                        decoration: BoxDecoration(
                          color: i == _page
                              ? accent
                              : p.muted.withOpacity(0.35),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 22),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: KeyedSubtree(
                      key: ValueKey(_page),
                      child: switch (_page) {
                        0 => MetalButton(
                          text: tr(context, 'start'),
                          icon: AI.bolt,
                          height: 62,
                          fontSize: 19,
                          onPressed: () => _go(1),
                        ),
                        3 => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MetalButton(
                              text: tr(context, 'allow'),
                              icon: AI.bell,
                              height: 62,
                              fontSize: 19,
                              onPressed: _notifications,
                            ),
                            textBtn(tr(context, 'not_now'), () => _go(4)),
                          ],
                        ),
                        4 => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MetalButton(
                              text: tr(context, 'add'),
                              icon: AI.plus,
                              height: 62,
                              fontSize: 19,
                              onPressed: () {
                                // Окно добавления откроется уже на главном экране.
                                context.read<SettingsStore>().pendingAdd = true;
                                _finish();
                              },
                            ),
                            textBtn(tr(context, 'not_now'), _finish),
                          ],
                        ),
                        _ => Row(
                          children: [
                            textBtn(tr(context, 'back'), () => _go(_page - 1)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: MetalButton(
                                text: tr(context, 'next'),
                                height: 62,
                                fontSize: 19,
                                onPressed: () => _go(_page + 1),
                              ),
                            ),
                          ],
                        ),
                      },
                    ),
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

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FxIn(
          kind: FxKind.fade,
          duration: const Duration(milliseconds: 400),
          child: const CinematicBrand(size: 310),
        ),
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: FxText(
            '${tr(context, 'ob_welcome')} $kBrand',
            kind: FxTextKind.lettersRise,
            delay: const Duration(milliseconds: 500),
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              color: p.text,
            ),
          ),
        ),
        const SizedBox(height: 14),
        FxIn(
          kind: FxKind.blurRise,
          delay: const Duration(milliseconds: 550),
          duration: const Duration(milliseconds: 500),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 34),
            child: Text(
              tr(context, 'ob_welcome_d'),
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 18, height: 1.35),
            ),
          ),
        ),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({
    required this.icon,
    required this.title,
    required this.text,
    this.ready = false,
  });
  final AI icon;
  final String title, text;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 190,
          height: 190,
          child: Stack(
            alignment: Alignment.center,
            children: [
              FxIn(
                kind: FxKind.zoomInSoft,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        context.accent.withOpacity(.35),
                        context.accent.withOpacity(.04),
                      ],
                    ),
                    border: Border.all(color: p.cardBorder),
                  ),
                ),
              ),
              if (ready) const FxStatus(kind: StatusKind.confetti, size: 190),
              if (ready)
                const FxStatus(kind: StatusKind.check, size: 96)
              else
                FxIn(
                  kind: FxKind.bounceIn,
                  delay: const Duration(milliseconds: 150),
                  child: AnimIcon(
                    icon,
                    size: 84,
                    color: context.accent,
                    loop: true,
                    duration: const Duration(milliseconds: 2600),
                    stroke: 1.6,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        FxIn(
          kind: FxKind.blurRise,
          delay: const Duration(milliseconds: 300),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
            ),
          ),
        ),
        const SizedBox(height: 14),
        FxIn(
          kind: FxKind.slideUpFade,
          delay: const Duration(milliseconds: 520),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 18, height: 1.35),
            ),
          ),
        ),
      ],
    );
  }
}

class _LanguagePage extends StatelessWidget {
  const _LanguagePage();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsStore>();
    final p = context.pal;
    final langs = languageOptions(context);
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            FxIn(
              kind: FxKind.rotateCw,
              child: AnimIcon(
                AI.globe,
                size: 44,
                color: context.accent,
                loop: true,
                duration: const Duration(seconds: 6),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: FxIn(
                kind: FxKind.slideRightFade,
                delay: const Duration(milliseconds: 120),
                child: Text(
                  tr(context, 'ob_lang'),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FxIn(
          kind: FxKind.fade,
          delay: const Duration(milliseconds: 250),
          child: Text(
            tr(context, 'ob_lang_d'),
            style: TextStyle(color: p.muted, fontSize: 17),
          ),
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < langs.length; i++)
          Appear(
            index: i + 2,
            kind: FxKind.flyLeft,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Pressable(
                kind: PressKind.soft,
                onTap: () => s.setLang(langs[i].$1),
                child: GlassCard(
                  selected: s.lang == langs[i].$1,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 18,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          langs[i].$2,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        transitionBuilder: (w, a) =>
                            ScaleTransition(scale: a, child: w),
                        child: s.lang == langs[i].$1
                            ? AnimIcon(
                                AI.check,
                                key: const ValueKey('on'),
                                size: 28,
                                color: context.accent,
                                active: true,
                              )
                            : const SizedBox(
                                key: ValueKey('off'),
                                width: 28,
                                height: 28,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ThemePage extends StatelessWidget {
  const _ThemePage();
  @override
  Widget build(BuildContext context) => const SingleChildScrollView(
    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
    child: AppearanceChooser(),
  );
}
