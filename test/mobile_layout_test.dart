import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';
import 'package:brovpn/core/theme.dart';
import 'package:brovpn/vpn/controller.dart';
import 'package:brovpn/ui/pages/logs_page.dart';
import 'package:brovpn/ui/pages/help_page.dart';
import 'controller_test.dart' show RecoveryEngine;

void main() {
  testWidgets('log filters fit a narrow phone with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'fx': false, 'lang': 'ru'});
    final prefs = await SharedPreferences.getInstance(),
        settings = SettingsStore(prefs);
    final c = VpnController(
      engine: RecoveryEngine(),
      prefs: prefs,
      settings: settings,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: c),
        ],
        child: MaterialApp(
          theme: buildTheme(AppThemeMode.dark, Colors.grey),
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(
              ctx,
            ).copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const Scaffold(body: LogsPage()),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    settings.dispose();
  });
  testWidgets('FAQ expands and reverses through intermediate heights', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'fx': false, 'lang': 'ru'});
    final settings = SettingsStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          theme: buildTheme(AppThemeMode.dark, Colors.grey),
          home: const HelpPage(),
        ),
      ),
    );
    final first = find.byType(ExpansionTile).first;
    final collapsed = tester.getSize(first).height;
    await tester.tap(
      find.descendant(of: first, matching: find.byType(ListTile)).first,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final opening = tester.getSize(first).height;
    expect(opening, greaterThan(collapsed));
    await tester.pumpAndSettle();
    final opened = tester.getSize(first).height;
    expect(opened, greaterThan(opening));
    await tester.tap(
      find.descendant(of: first, matching: find.byType(ListTile)).first,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 175));
    expect(tester.getSize(first).height, lessThan(opened));
    expect(tester.getSize(first).height, greaterThan(collapsed));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
}
