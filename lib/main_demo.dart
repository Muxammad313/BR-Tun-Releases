import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'core/settings.dart';
import 'vpn/controller.dart';
import 'vpn/models.dart';
import 'vpn/sub_parser.dart';
import 'demo/demo_runtime.dart';

List<ServerNode> showcaseNodes(List<dynamic> catalog) {
  return <ServerNode>[
    for (final country in catalog)
      for (final city in country['cities'] as List<dynamic>)
        parseLink(
          'vless://00000000-0000-4000-8000-000000000001@${country['id']}-${city[1].toString().toLowerCase()}.example.invalid:443?security=tls#${Uri.encodeComponent('${String.fromCharCodes((country['id'] as String).toUpperCase().codeUnits.map((c) => 0x1F1E6 + c - 65))} ${country['name']} · ${city[0]}')}',
        )!,
  ];
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Never read or overwrite an installed client's saved subscriptions.
  // Demo preferences are isolated from the installed app and real accounts.
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({
    'onboarded': true,
    'lang': 'ru',
    'proxyConsent': true,
    'autoUpdate': false,
    'autoPing': false,
    'haptics': false,
  });
  final prefs = await SharedPreferences.getInstance(),
      settings = SettingsStore(prefs),
      engine = ShowcaseEngine();
  final vpn = ShowcaseController(
    engine: engine,
    prefs: prefs,
    settings: settings,
  );
  final catalog =
      jsonDecode(await rootBundle.loadString('assets/demo/countries.json'))
          as List<dynamic>;
  final nodes = showcaseNodes(catalog);
  vpn.subscriptions.add(
    Subscription(
      id: 'showcase',
      name: 'Пример подписки',
      url: 'https://example.invalid/demo',
      servers: nodes,
      expires: DateTime.now().add(const Duration(days: 24)),
      usedBytes: 13421772800,
      totalBytes: 107374182400,
      lastUpdate: DateTime.now(),
    ),
  );
  vpn.configs.add(
    parseLink(
      'trojan://demo@custom.example.invalid:443#${Uri.encodeComponent('Мой конфиг')}',
    )!,
  );
  vpn.pings.addAll({
    for (var i = 0; i < nodes.length; i++) nodes[i].id: 32 + i * 11,
  });
  vpn.selected = nodes.first;
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsStore>.value(value: settings),
        ChangeNotifierProvider<VpnController>.value(value: vpn),
      ],
      child: const BroApp(),
    ),
  );
}
