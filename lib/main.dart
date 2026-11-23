import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/settings.dart';
import 'vpn/controller.dart';
import 'vpn/engine.dart';
import 'vpn/engine_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsStore(prefs);
  // Android: native VPN. Windows local runtime: real Xray system proxy.
  final VpnEngine engine = createEngine();
  final vpn = VpnController(engine: engine, prefs: prefs, settings: settings);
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
