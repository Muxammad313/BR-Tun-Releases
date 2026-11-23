import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';
import 'package:brovpn/core/theme.dart';
import 'package:brovpn/ui/fx/anim_icon.dart';
import 'package:brovpn/ui/widgets/brand_mark.dart';
import 'package:brovpn/ui/widgets/nav.dart';
import 'package:brovpn/ui/widgets/living_nav_icon.dart';

void main() {
  late SettingsStore settings;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStore(await SharedPreferences.getInstance());
  });
  Widget wrap(Widget child) => ChangeNotifierProvider.value(
    value: settings,
    child: MaterialApp(
      theme: buildTheme(AppThemeMode.dark, accents.first.color),
      home: Scaffold(body: child),
    ),
  );
  CustomPainter painter(WidgetTester tester, Finder icon) => tester
      .widget<CustomPaint>(
        find.descendant(of: icon, matching: find.byType(CustomPaint)).first,
      )
      .painter!;
  test('tempo honors long explicit durations and user-requested slowdown', () {
    expect(iconActionDuration(AI.bell).inMilliseconds, 1850);
    for (final icon in [AI.cloud, AI.clock, AI.layers]) {
      expect(iconActionDuration(icon).inMilliseconds, 1110);
    }
    expect(iconActionDuration(AI.sliders).inMilliseconds, 1480);
    expect(iconActionDuration(AI.refresh).inMilliseconds, 1520);
    expect(iconActionDuration(AI.check).inMilliseconds, 620);
    expect(iconActionDuration(AI.shield).inMilliseconds, 680);
    expect(
      iconActionDuration(AI.folder, const Duration(seconds: 5)),
      const Duration(seconds: 5),
    );
    expect(iconCycleProgress(.9, iconActionDuration(AI.check)), 1);
  });
  testWidgets('selected config navigation keeps moving after first cycle', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(FloatingNav(index: 2, onChanged: (_) {})));
    final folder = find.byWidgetPredicate(
      (w) => w is LivingNavIcon && w.folder,
    );
    await tester.pump(const Duration(milliseconds: 2450));
    final before = painter(tester, folder);
    await tester.pump(const Duration(milliseconds: 220));
    expect(painter(tester, folder).shouldRepaint(before), isTrue);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Earth keeps rotating slowly after pointer exit', (tester) async {
    await tester.pumpWidget(
      wrap(const Center(child: AnimIcon(AI.globe, size: 80))),
    );
    final icon = find.byType(AnimIcon);
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(icon));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final before = painter(tester, icon);
    await tester.pump(const Duration(milliseconds: 200));
    expect(painter(tester, icon).shouldRepaint(before), isTrue);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    final stopped = painter(tester, icon);
    await tester.pump(const Duration(milliseconds: 300));
    expect(painter(tester, icon).shouldRepaint(stopped), isTrue);
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('all icons render at several points of their loops', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Wrap(
          children: [
            for (final icon in AI.values) AnimIcon(icon, size: 48, loop: true),
          ],
        ),
      ),
    );
    for (final ms in [200, 350, 900, 1600, 700]) {
      await tester.pump(Duration(milliseconds: ms));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('logo is vector-only and respects disabled animations', (
    tester,
  ) async {
    settings.toggle('fx', false);
    await tester.pumpWidget(wrap(const BrandMark(size: 240, animate: true)));
    expect(find.byType(Image), findsNothing);
    final before = painter(tester, find.byType(BrandMark));
    await tester.pump(const Duration(seconds: 2));
    expect(
      painter(tester, find.byType(BrandMark)).shouldRepaint(before),
      isFalse,
    );
  });
  testWidgets('vector logo draws progressively on transparent canvas', (
    tester,
  ) async {
    await tester.runAsync(() async {
      Future<int> pixels(double progress) async {
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec);
        BrandOutlinePainter(
          progress: progress,
        ).paint(canvas, const Size(256, 256));
        final picture = rec.endRecording();
        final image = await picture.toImage(256, 256);
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        expect(bytes[3], 0);
        expect(bytes[bytes.length - 1], 0);
        var visible = 0;
        for (var i = 3; i < bytes.length; i += 4) {
          if (bytes[i] > 0) visible++;
        }
        picture.dispose();
        image.dispose();
        return visible;
      }

      final partial = await pixels(.3);
      final full = await pixels(1);
      expect(full, greaterThan(partial * 1.5));
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      canvas.drawColor(const Color(0xff181a1c), BlendMode.src);
      for (var i = 0; i < 3; i++) {
        canvas.save();
        canvas.translate(i * 300, 0);
        BrandOutlinePainter(
          progress: [.2, .65, 1.0][i],
        ).paint(canvas, const Size(300, 300));
        canvas.restore();
      }
      final picture = rec.endRecording();
      final image = await picture.toImage(900, 300);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        '../brtun05-vector-preview.png',
      ).writeAsBytesSync(data!.buffer.asUint8List());
      picture.dispose();
      image.dispose();
    });
  });
  testWidgets(
    'liquid navigation commits the section under the released finger',
    (tester) async {
      int? selected;
      await tester.pumpWidget(
        wrap(FloatingNav(index: 0, onChanged: (i) => selected = i)),
      );
      final nav = find.byType(FloatingNav);
      final bounds = tester.getRect(nav);
      await tester.dragFrom(
        Offset(bounds.left + 60, bounds.center.dy),
        Offset(bounds.width - 100, 0),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(selected, 4);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
