import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';
import 'package:brovpn/core/theme.dart';
import 'package:brovpn/demo/demo_runtime.dart';
import 'package:brovpn/vpn/controller.dart';
import 'package:brovpn/vpn/engine.dart';
import 'package:brovpn/vpn/sub_parser.dart';
import 'package:brovpn/vpn/shop_client.dart';
import 'package:brovpn/ui/pages/shop_page.dart';
import 'package:brovpn/ui/widgets/nav.dart';
import 'controller_test.dart' show RecoveryEngine;

void main() {
  testWidgets(
    'showcase connection is cancellable and never leaves a running timer',
    (tester) async {
      final engine = ShowcaseEngine(),
          node = parseLink(
            'vless://00000000-0000-4000-8000-000000000001@demo.example.invalid:443#Demo',
          )!;
      final connect = engine.connect(node, const TuneOptions());
      expect(engine.status, VpnStatus.connecting);
      await engine.disconnect();
      await tester.pump(const Duration(milliseconds: 1200));
      await connect;
      expect(engine.status, VpnStatus.disconnected);
      expect(engine.downBps, 0);
      engine.dispose();
    },
  );
  test(
    'showcase shop cannot create a payment or restore real purchases',
    () async {
      final client = ShowcaseShopClient();
      await client.setup();
      expect((await client.call('/api/app/config'))['plans'], isNotEmpty);
      await expectLater(
        client.call('/api/app/order', body: {}),
        throwsA(isA<ShopException>()),
      );
      await expectLater(
        client.restore('private key'),
        throwsA(isA<ShopException>()),
      );
    },
  );
  testWidgets(
    'shop footer stays above the floating navigation after scrolling',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'fx': false, 'lang': 'ru'});
      final p = await SharedPreferences.getInstance(),
          settings = SettingsStore(p),
          controller = VpnController(
            engine: RecoveryEngine(),
            prefs: p,
            settings: settings,
          );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: controller),
          ],
          child: MaterialApp(
            theme: buildTheme(AppThemeMode.dark, Colors.grey),
            home: Scaffold(
              extendBody: true,
              body: ShopPage(client: ShowcaseShopClient()),
              bottomNavigationBar: FloatingNav(index: 4, onChanged: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -1500));
      await tester.pumpAndSettle();
      final footer = find.text('Конфиденциальность');
      expect(footer, findsOneWidget);
      expect(
        tester.getBottomRight(footer).dy,
        lessThan(tester.getTopLeft(find.byType(FloatingNav)).dy),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      settings.dispose();
    },
  );
}
