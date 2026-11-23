import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';
import 'package:brovpn/core/theme.dart';
import 'package:brovpn/vpn/engine.dart';
import 'package:brovpn/ui/fx/flag_icon.dart';
import 'package:brovpn/ui/widgets/connect_button.dart';
import 'package:brovpn/ui/widgets/appearance_picker.dart';
import 'package:brovpn/ui/widgets/nav.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SettingsStore settings;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStore(await SharedPreferences.getInstance());
    settings.setLang("ru");
  });
  Widget wrap(Widget child, {bool light = false}) =>
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          theme: buildTheme(
            light ? AppThemeMode.light : AppThemeMode.dark,
            accents.first.color,
          ),
          home: Scaffold(body: child),
        ),
      );
  testWidgets('dragging the glass lens survives unrelated parent rebuilds', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late StateSetter rebuild;
    var index = 0, requested = 0;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, update) {
            rebuild = update;
            return Align(
              alignment: Alignment.bottomCenter,
              child: FloatingNav(index: index, onChanged: (i) => requested = i),
            );
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final nav = find.byType(FloatingNav), rect = tester.getRect(nav);
    final gesture = await tester.startGesture(
      Offset(rect.left + 44, rect.top + 30),
    );
    await gesture.moveTo(Offset(rect.right - 70, rect.top + 30));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    final lens = find
        .byWidgetPredicate(
          (w) =>
              w is CustomPaint &&
              w.foregroundPainter?.runtimeType.toString() == '_GlassRim',
        )
        .last;
    final before = tester.getTopLeft(lens).dx;
    expect(requested, greaterThan(0));
    rebuild(() {});
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getTopLeft(lens).dx, greaterThan(before - 8));
    rebuild(() => index = requested);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getTopLeft(lens).dx, greaterThan(170));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  test('brand default is silver and dark background has no blue tint', () {
    expect(settings.accentId, 'silver');
    final p = buildTheme(
      AppThemeMode.dark,
      accents.first.color,
    ).extension<AppPalette>()!;
    expect((p.bgBottom.r - p.bgBottom.b).abs(), lessThan(.02));
  });
  test('silver filled controls use dark readable foreground', () {
    for (final mode in [AppThemeMode.dark, AppThemeMode.light]) {
      final theme = buildTheme(mode, accents.first.color);
      final fg = theme.filledButtonTheme.style!.foregroundColor!.resolve({})!;
      final bg = accents.first.color;
      final ratio =
          (bg.computeLuminance() + .05) / (fg.computeLuminance() + .05);
      expect(ratio, greaterThan(4.5));
    }
  });
  testWidgets('visual theme cards work at narrow width', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      wrap(
        const SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: AppearanceChooser(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Светлая'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(settings.themeMode, AppThemeMode.light);
    expect(tester.takeException(), isNull);
  });
  testWidgets('navigation fits 320px with all five labels', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      wrap(
        Align(
          alignment: Alignment.bottomCenter,
          child: FloatingNav(index: 4, onChanged: (_) {}),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('Настройки'), findsOneWidget);
  });
  testWidgets('known country displays a flag and unknown uses a photo', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(const Row(children: [FlagIcon('UK'), FlagIcon('XX'), FlagIcon('')])),
    );
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('chrome button handles press and connection transitions', (
    tester,
  ) async {
    var pressed = 0;
    for (final status in VpnStatus.values) {
      await tester.pumpWidget(
        wrap(
          Center(
            child: ConnectButton(
              status: status,
              uptime: const Duration(seconds: 14),
              onTap: () => pressed++,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(
      wrap(
        Center(
          child: ConnectButton(
            status: VpnStatus.disconnected,
            uptime: Duration.zero,
            onTap: () => pressed++,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(InkWell));
    expect(pressed, 1);
    await tester.pumpWidget(const SizedBox());
  });
}
