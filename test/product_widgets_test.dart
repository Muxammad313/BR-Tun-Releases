import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';
import 'package:brovpn/core/theme.dart';
import 'package:brovpn/ui/pages/shop_page.dart';
import 'package:brovpn/ui/pages/quality_page.dart';
import 'package:brovpn/ui/pages/privacy_page.dart';
import 'package:brovpn/ui/pages/help_page.dart';
import 'package:brovpn/ui/pages/home_page.dart';
import 'package:brovpn/vpn/shop_client.dart';
import 'package:brovpn/vpn/controller.dart';
import 'controller_test.dart' show TestEngine;

class FakeShop extends ShopClient {
  @override
  Future<void> setup([String? address]) async {
    base = 'https://test.invalid';
  }

  @override
  Future<Map<String, dynamic>> call(
    String path, {
    Map<String, dynamic>? body,
    String? idempotency,
  }) async => path == '/api/app/config'
      ? {
          'plans': [
            {'id': 'month', 'title': '30 дней', 'price': 199, 'days': 30},
          ],
          'methods': [
            {'id': 'balance', 'title': 'Баланс'},
          ],
          'trial_enabled': false,
        }
      : {'balance': 0, 'orders': []};
}

void main() {
  testWidgets('product screens fit 320px and large text without exceptions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'fx': false, 'lang': 'ru'});
    final prefs = await SharedPreferences.getInstance(),
        settings = SettingsStore(prefs);
    final controller = VpnController(
      engine: TestEngine(),
      prefs: prefs,
      settings: settings,
    );
    for (final page in [
      const HomePage(),
      ShopPage(client: FakeShop()),
      const QualityPage(),
      const PrivacyPage(),
      const HelpPage(),
    ]) {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: controller),
          ],
          child: MaterialApp(
            theme: buildTheme(AppThemeMode.dark, Colors.grey.shade300),
            builder: (_, child) => MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 900),
                textScaler: TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: page is HomePage ? Scaffold(body: page) : page,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: '${page.runtimeType}');
      if (page is ShopPage) expect(find.text('30 дней'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    controller.dispose();
    settings.dispose();
  });
}
