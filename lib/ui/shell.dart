import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/settings.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../vpn/controller.dart';
import '../vpn/engine.dart';
import 'fx/anim_icon.dart';
import 'widgets/connection_action.dart';
import 'pages/add_sheet.dart';
import 'pages/configs_page.dart';
import 'pages/home_page.dart';
import 'pages/shop_page.dart';
import 'pages/settings_page.dart';
import 'pages/subscriptions_page.dart';
import 'widgets/nav.dart';

/// Каркас: на телефоне — плавающая навигация снизу, на широких экранах (ТВ, ПК) — боковая панель.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  int _index = 0;
  int _navigationRevision = 0;
  bool _navigating = false;
  final _pageController = PageController();
  DateTime? _swipeAt;
  Offset? _swipeStart;
  Timer? _swipeTimer;
  bool _swipeVisible = false;
  @override
  void dispose() {
    _swipeTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Widget get _gestureBody => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (e) {
      final c = context.read<VpnController>();
      _swipeAt = DateTime.now();
      _swipeStart =
          _index == 0 &&
              context.read<SettingsStore>().swipeConnect &&
              c.status == VpnStatus.disconnected &&
              c.hasAnything
          ? e.localPosition
          : null;
    },
    onPointerCancel: (_) => _swipeStart = null,
    onPointerUp: (e) {
      final start = _swipeStart;
      _swipeStart = null;
      if (start == null) return;
      final delta = e.localPosition - start;
      if (delta.dy < -90 &&
          delta.dy.abs() > delta.dx.abs() * 2 &&
          DateTime.now().difference(_swipeAt!).inMilliseconds < 1400) {
        setState(() => _swipeVisible = true);
        _swipeTimer?.cancel();
        _swipeTimer = Timer(const Duration(milliseconds: 1200), () {
          if (mounted) setState(() => _swipeVisible = false);
        });
        requestVpnToggle(context, swipe: true);
      }
    },
    child: Stack(
      children: [
        Positioned.fill(child: _body),
        Positioned(
          top: 8,
          left: 20,
          right: 20,
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _swipeVisible
                  ? Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: context.pal.bgBottom,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: context.accent),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AnimIcon(AI.power, loop: true),
                            const SizedBox(width: 10),
                            Text(tr(context, 'connecting')),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = context.read<SettingsStore>();
      if (s.pendingAdd) {
        s.pendingAdd = false;
        showAddSheet(context);
      }
    });
  }

  /// Переключение вкладки из других экранов (например, шестерёнка на главной).
  void go(int i) async {
    if (i == _index) return;
    final revision = ++_navigationRevision;
    _navigating = true;
    setState(() => _index = i);
    try {
      if (_pageController.hasClients)
        await _pageController.animateToPage(
          i,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
    } finally {
      if (revision == _navigationRevision) _navigating = false;
    }
  }

  static const _pages = <Widget>[
    HomePage(),
    SubscriptionsPage(),
    ConfigsPage(),
    SettingsPage(),
    ShopPage(),
  ];

  Widget get _body => PageView.builder(
    controller: _pageController,
    itemCount: _pages.length,
    onPageChanged: (value) {
      if (!_navigating) setState(() => _index = value);
    },
    itemBuilder: (_, i) =>
        _KeepPage(key: PageStorageKey('section-$i'), child: _pages[i]),
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              SideNav(index: _index, onChanged: go),
              Expanded(child: _gestureBody),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      extendBody: true,
      body: SafeArea(bottom: false, child: _gestureBody),
      bottomNavigationBar: SafeArea(
        child: FloatingNav(index: _index, onChanged: go),
      ),
    );
  }
}

class _KeepPage extends StatefulWidget {
  const _KeepPage({super.key, required this.child});
  final Widget child;
  @override
  State<_KeepPage> createState() => _KeepPageState();
}

class _KeepPageState extends State<_KeepPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
