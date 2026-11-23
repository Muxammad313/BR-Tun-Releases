import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';
import 'package:brovpn/core/theme.dart';
import 'package:brovpn/ui/pages/fragment_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SettingsStore settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStore(await SharedPreferences.getInstance());
    settings.setLang('ru');
  });

  Widget app() => ChangeNotifierProvider.value(
    value: settings,
    child: MaterialApp(
      theme: buildTheme(AppThemeMode.dark, accents.first.color),
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showFragmentSheet(ctx, settings),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app());
    await tester.tap(find.text('open'));
    // Схема крутится бесконечно, поэтому pumpAndSettle здесь не подходит.
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('окно открывается, схема нарисована', (tester) async {
    await open(tester);
    expect(find.text('Фрагментация и шумы'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('выбор профиля меняет настройки и подпись схемы', (tester) async {
    settings.toggle('fragment', true);
    await open(tester);
    final chip = find.text('Сильный');
    await tester.ensureVisible(chip);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(chip);
    await tester.pump(const Duration(milliseconds: 500));
    expect(settings.fragLength, '10-30');
    expect(find.textContaining('байт'), findsWidgets);
  });

  testWidgets('при выключенных эффектах анимация не крутится вечно', (
    tester,
  ) async {
    settings.toggle('fx', false);
    await open(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Фрагментация и шумы'), findsOneWidget);
  });
}
