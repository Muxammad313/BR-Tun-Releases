import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/brand.dart';
import 'core/runtime_mode.dart';
import 'core/l10n.dart';
import 'core/settings.dart';
import 'core/theme.dart';
import 'ui/fx/fx.dart';
import 'ui/pages/onboarding_page.dart';
import 'ui/shell.dart';
import 'vpn/controller.dart';
import 'vpn/sub_parser.dart';

class BroApp extends StatefulWidget {
  const BroApp({super.key});

  @override
  State<BroApp> createState() => _BroAppState();
}

class _BroAppState extends State<BroApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<Uri>? _sub;

  @override
  void initState() {
    super.initState();
    final vpn = context.read<VpnController>();
    // Фоновое обновление подписок и пинг при запуске.
    WidgetsBinding.instance.addPostFrameCallback((_) => vpn.onAppStart());
    _listenLinks();
  }

  /// brotun://add/<ссылка> — добавление подписки одним тапом (из бота, сайта, QR).
  Future<void> _listenLinks() async {
    if (kIsWeb) return;
    try {
      final links = AppLinks();
      final first = await links.getInitialLink();
      if (first != null) unawaited(_onLink(first));
      _sub = links.uriLinkStream.listen(_onLink);
    } catch (_) {}
  }

  Future<void> _onLink(Uri uri) async {
    if (uri.scheme != kScheme) return;
    final vpn = context.read<VpnController>();
    String msg;
    try {
      final n = await vpn.handleDeepLink(uri);
      if (!mounted) return;
      msg = tr(context, 'added_n').replaceAll('{n}', '$n');
    } on SubException catch (e) {
      if (!mounted) return;
      msg = errText(context, e);
    }
    _messenger.currentState?.showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsStore>();
    final accent = accentById(s.accentId).color;
    final light = buildTheme(AppThemeMode.light, accent, flat: s.flat);
    final dark = buildTheme(
      s.themeMode == AppThemeMode.darkBlue
          ? AppThemeMode.darkBlue
          : AppThemeMode.dark,
      accent,
      flat: s.flat,
    );
    final mode = switch (s.themeMode) {
      AppThemeMode.system => ThemeMode.system,
      AppThemeMode.light => ThemeMode.light,
      _ => ThemeMode.dark,
    };
    return MaterialApp(
      title: kBrand,
      scaffoldMessengerKey: _messenger,
      debugShowCheckedModeBanner: false,
      theme: light,
      darkTheme: dark,
      themeMode: mode,
      themeAnimationDuration: const Duration(milliseconds: 450),
      themeAnimationCurve: Curves.easeOutCubic,
      builder: (context, child) => kDemoMode
          ? Column(
              children: [
                Material(
                  color: const Color(0xff161b21),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 7,
                        horizontal: 8,
                      ),
                      child: Text(
                        tr(context, 'demo_banner'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xffbac8d7),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: _Backdrop(child: child ?? const SizedBox())),
              ],
            )
          : _Backdrop(child: child ?? const SizedBox()),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        child: s.onboarded
            ? const Shell(key: ValueKey('shell'))
            : const OnboardingPage(key: ValueKey('onboarding')),
      ),
    );
  }
}

/// Фон: градиент из темы + (если не «простая тема») медленное «северное сияние». Цвета плавно перетекают при смене темы.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<AppPalette>()!;
    final st = context.watch<SettingsStore>();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.bgTop, p.bgBottom],
        ),
      ),
      child: Stack(
        children: [
          if (!st.flat &&
              st.fx &&
              st.accentId != 'silver' &&
              !MediaQuery.disableAnimationsOf(context))
            const Positioned.fill(
              child: AmbientBg(kind: BgKind.aurora, intensity: .8),
            ),
          child,
        ],
      ),
    );
  }
}
