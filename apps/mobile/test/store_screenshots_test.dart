@Skip(
  'Writes the store assets, so it needs this machine\'s fonts. '
  'Run it with: flutter test --run-skipped test/store_screenshots_test.dart',
)
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_qibla_compass/qibla_compass.dart';

import 'package:sakina_mobile/main_screenshots.dart';
import 'package:sakina_mobile/src/compass_source.dart';
import 'package:sakina_asma/sakina_asma.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = Key('shot');

/// Where the eight store shots land. A directory from the environment, so
/// CI can put them where the artifact step picks them up.
final String _out = Platform.environment['SAKINA_SHOTS_DIR'] ?? '/tmp/shots';

/// A phone held flat and roughly facing the qibla, so the qibla screen shows
/// a live needle instead of the "no sensor" line.
final class _FakeCompass implements CompassSource {
  final _controller = StreamController<CompassSample>.broadcast();
  @override
  Stream<CompassSample> get samples => _controller.stream;
  void emit() {
    if (!_controller.isClosed) {
      _controller.add(
        const CompassSample(
          ax: 0.2,
          ay: 0.1,
          az: 9.8,
          mx: -18.0,
          my: 12.0,
          mz: -38.0,
        ),
      );
    }
  }

  @override
  void dispose() => _controller.close();
}

Future<void> _loadFamily(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    loader.addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
  }
  await loader.load();
}

Future<void> _capture(WidgetTester tester, String path, double ratio) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
  final image = await tester.runAsync(
    () => boundary.toImage(pixelRatio: ratio),
  );
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  Directory(path).parent.createSync(recursive: true);
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
  image!.dispose();
  // ignore: avoid_print
  print('WROTE $path');
}

Future<void> _settleHome(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    if (tester.any(find.text('مواقيت اليوم'))) break;
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Pumps until [finder] is on screen, without pumpAndSettle: the app runs
/// timers of its own and a settle would wait for them.
Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Scrolls the tools row up until [target] is inside the visible surface.
Future<void> _dragTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 12; i++) {
    if (target.evaluate().isNotEmpty) {
      final box = tester.getRect(target);
      if (box.top > 0 && box.bottom < 790) return;
    }
    final scrollable = find.byType(Scrollable);
    if (scrollable.evaluate().isEmpty) return;
    await tester.drag(scrollable.last, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// Drops the keyboard focus, so a capture does not carry the text caret. A
/// TextField draws its cursor while it owns the focus, and the shutter cannot
/// tell the difference between that and a real user's typing.
Future<void> _unfocus(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Closes the pushed screen the way the back button does.
Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 600));
  // The Quran screen opens the mushaf index and its page images off the fake
  // clock, so pumping alone leaves the capture on "بنفتح المصحف...". Real
  // time lets that work finish before the shutter.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 1500)),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _shoot(
  WidgetTester tester, {
  required Size physical,
  required double dpr,
  required double ratio,
  required String home,
  required Map<String, String> tabs,
}) async {
  tester.view.physicalSize = physical;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  final compass = _FakeCompass();
  addTearDown(compass.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _key,
      child: SakinaScreenshotsApp(
        now: () => DateTime(2026, 12, 30, 12),
        compassSource: compass,
      ),
    ),
  );
  await _settleHome(tester);
  await _capture(tester, home, ratio);
  compass.emit();
  await tester.pump(const Duration(milliseconds: 200));
  for (final entry in tabs.entries) {
    await _openTab(tester, entry.key);
    await _capture(tester, entry.value, ratio);
  }
  // Tear the app down here: its compass timer and asset probes would keep the
  // test's event loop busy after the last capture.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 4));
  // ignore: avoid_print
  print('DONE');
}

/// The three screens that open from the tools row on home: fasting, zakat and
/// the names of Allah. They are pushed routes rather than tabs, so they get
/// their own pass over the app.
Future<void> _shootTools(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 2.4;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _key,
      child: SakinaScreenshotsApp(now: () => DateTime(2026, 12, 31, 12)),
    ),
  );
  await _settleHome(tester);

  await _dragTo(tester, find.text('الصيام'));
  await tester.ensureVisible(find.text('الصيام'));
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(find.text('الصيام'));
  await _pumpUntil(tester, find.text('تسجيل النهاردة'));
  await tester.pump(const Duration(milliseconds: 400));
  await _capture(tester, '$_out/06-fasting.png', 2.4);
  await _back(tester);

  await tester.ensureVisible(find.text('الزكاة'));
  await tester.tap(find.text('الزكاة'));
  await _pumpUntil(tester, find.text('الفلوس'));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.enterText(find.byType(TextField).first, '600000');
  await tester.pump(const Duration(milliseconds: 200));
  await _unfocus(tester);
  await _capture(tester, '$_out/07-zakat.png', 2.4);

  // The answer needs the gold price the nisab is measured against.
  await _dragTo(tester, find.text('سعر جرام الذهب عيار ٢٤'));
  await tester.enterText(find.byType(TextField).at(2), '6000');
  await tester.pump(const Duration(milliseconds: 200));
  await _unfocus(tester);
  await _dragTo(tester, find.text('الزكاة الواجبة'));
  await _capture(tester, '$_out/08-zakat-result.png', 2.4);
  await _back(tester);

  await tester.drag(find.byType(Scrollable).last, const Offset(0, -160));
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(find.text('الأسماء الحسنى'), warnIfMissed: false);
  await _pumpUntil(tester, find.text(kAsmaNames.first.nameAr));
  await tester.pump(const Duration(milliseconds: 400));
  await _capture(tester, '$_out/09-asma.png', 2.4);

  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 4));
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // The app probes the books index and the packs on the first frame, and the
    // qibla screen reads its calibration. With no platform behind them the
    // probe throws MissingPluginException and the capture stops at that
    // screen. One directory answers all of them.
    Directory('$_out/support').createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => '$_out/support',
        );

    // flutter_test draws with a glyph-less test font, so a capture taken in it
    // is boxes. Load a real Arabic face under the family the theme asks for,
    // and the icons' own font, and the pixels are the app's own text.
    // One family, two faces: the Arabic face shapes the text, and the Latin
    // face carries the glyphs it lacks (the degree sign, the ellipsis). Both
    // are registered together so the engine falls back inside the family
    // instead of drawing a box.
    await _loadFamily('Roboto', [
      '/usr/share/fonts/truetype/noto/NotoNaskhArabic-Regular.ttf',
    ]);
    final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/tmp/flutter';
    await _loadFamily('RobotoLatin', [
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    ]);
    await _loadFamily('MaterialIcons', [
      '$flutterRoot/bin/cache/artifacts/material_fonts/'
          'MaterialIcons-Regular.otf',
    ]);
  });

  testWidgets('the eight store screens 1080x1920', (tester) async {
    await _shoot(
      tester,
      physical: const Size(1080, 1920),
      dpr: 2.4,
      ratio: 2.4,
      home: '$_out/01-home.png',
      tabs: {
        'القبلة': '$_out/02-qibla.png',
        'القرآن': '$_out/03-quran.png',
        'الأذكار': '$_out/04-adhkar.png',
        'الإعدادات': '$_out/05-settings.png',
      },
    );
    await _shootTools(tester);
  });

  testWidgets('store screenshots 1080x1920', (tester) async {
    await _shoot(
      tester,
      physical: const Size(1080, 1920),
      dpr: 2.4,
      ratio: 2.4,
      home: '../../store/assets/01-home.png',
      tabs: {'القبلة': '../../store/assets/02-qibla.png'},
    );
  });

  testWidgets('design system screens 720x1280', (tester) async {
    const base = '../../packages/sakina_design_system/screenshots';
    await _shoot(
      tester,
      physical: const Size(720, 1280),
      dpr: 2,
      ratio: 2,
      home: '$base/sakina-home.png',
      tabs: {
        'القبلة': '$base/sakina-qibla.png',
        'القرآن': '$base/sakina-quran.png',
        'الأذكار': '$base/sakina-adhkar.png',
        'الإعدادات': '$base/sakina-settings.png',
      },
    );
  });
}
