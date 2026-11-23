import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';
import 'package:brovpn/core/theme.dart';
import 'package:brovpn/vpn/controller.dart';
import 'package:brovpn/vpn/engine.dart';
import 'package:brovpn/ui/widgets/connection_action.dart';
import 'package:brovpn/ui/widgets/animated_stopwatch.dart';
import 'package:brovpn/ui/shell.dart';
import 'package:brovpn/ui/widgets/nav.dart';
import 'controller_test.dart' show RecoveryEngine;

const config =
    'vless://00000000-0000-4000-8000-000000000001@example.com:443?security=tls#Test';
void main() {
  testWidgets(
    'Windows proxy consent is asked once and survives next connection',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      SharedPreferences.setMockInitialValues({'fx': false, 'lang': 'ru'});
      final prefs = await SharedPreferences.getInstance(),
          s = SettingsStore(prefs),
          engine = RecoveryEngine();
      final c = VpnController(engine: engine, prefs: prefs, settings: s);
      await c.addInput(config);
      c.select(c.configs.first);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: s),
            ChangeNotifierProvider.value(value: c),
          ],
          child: MaterialApp(
            theme: buildTheme(AppThemeMode.dark, Colors.grey),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => requestVpnToggle(ctx),
                  child: const Text('toggle'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('toggle'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Подключить'));
      await tester.pumpAndSettle();
      expect(engine.connections, 1);
      expect(prefs.getBool('proxyConsent'), true);
      await c.disconnect();
      await tester.tap(find.text('toggle'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(engine.connections, 2);
      await tester.pumpWidget(const SizedBox.shrink());
      c.dispose();
      s.dispose();
    },
  );
  testWidgets(
    'upward gesture connects but never disconnects an active session',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      SharedPreferences.setMockInitialValues({
        'fx': false,
        'lang': 'ru',
        'proxyConsent': true,
      });
      final prefs = await SharedPreferences.getInstance(),
          s = SettingsStore(prefs),
          engine = RecoveryEngine();
      final c = VpnController(engine: engine, prefs: prefs, settings: s);
      await c.addInput(config);
      c.select(c.configs.first);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: s),
            ChangeNotifierProvider.value(value: c),
          ],
          child: MaterialApp(
            theme: buildTheme(AppThemeMode.dark, Colors.grey),
            home: const Shell(),
          ),
        ),
      );
      await tester.pump();
      await tester.dragFrom(const Offset(250, 400), const Offset(0, -100));
      await tester.pump();
      expect(engine.connections, 1);
      expect(c.status, VpnStatus.connected);
      await tester.dragFrom(const Offset(250, 400), const Offset(0, -100));
      await tester.pump();
      expect(engine.connections, 1);
      expect(c.status, VpnStatus.connected);
      await tester.dragFrom(const Offset(600, 300), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<FloatingNav>(find.byType(FloatingNav)).index, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      c.dispose();
      s.dispose();
    },
  );
  testWidgets('stopwatch advances locally and ignores a stale backend second', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'fx': false});
    final prefs = await SharedPreferences.getInstance(),
        settings = SettingsStore(prefs);
    final semantics = tester.ensureSemantics();
    Future<void> show(Duration elapsed) => tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          theme: buildTheme(AppThemeMode.dark, Colors.grey),
          home: Scaffold(body: AnimatedStopwatch(elapsed: elapsed)),
        ),
      ),
    );
    await show(Duration.zero);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.bySemanticsLabel('00:00:01'), findsOneWidget);
    await show(Duration.zero);
    await tester.pump();
    expect(find.bySemanticsLabel('00:00:01'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    semantics.dispose();
  });
}
