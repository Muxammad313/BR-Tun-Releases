import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';

void main() {
  test(
    'new installations send public sites through the selected route',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsStore(await SharedPreferences.getInstance());
      expect(settings.routing, 'global');
      settings.dispose();
    },
  );

  test(
    'updating preserves an explicitly selected smart routing mode',
    () async {
      SharedPreferences.setMockInitialValues({'routing': 'smart'});
      final settings = SettingsStore(await SharedPreferences.getInstance());
      expect(settings.routing, 'smart');
      settings.dispose();
    },
  );
}
