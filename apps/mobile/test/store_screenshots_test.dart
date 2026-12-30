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

const _key = Key('shot');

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
    final bytes = File(path).readAsBytesSync();
    loader.addFont(
      Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
    );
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

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 600));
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

void main() {
  setUpAll(() async {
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
    await _loadFamily('RobotoLatin', [
      '/tmp/sdk/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    ]);
    await _loadFamily('MaterialIcons', [
      '/tmp/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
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
