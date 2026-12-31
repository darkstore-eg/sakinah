@Skip(
  'Writes the screenshots of the three new screens, so it needs this '
  "machine's fonts. Run it with: flutter test --run-skipped "
  'test/tools_screenshots_test.dart',
)
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_asma/sakina_asma.dart';
import 'package:sakina_mobile/main_screenshots.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = Key('shot');

/// Where the PNGs land. A directory from the environment, so the run can put
/// them wherever the delivery needs them.
final String _out = Platform.environment['SAKINA_SHOTS_DIR'] ?? '/tmp/shots';

Future<void> _loadFamily(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    loader.addFont(
      Future.value(ByteData.view(file.readAsBytesSync().buffer)),
    );
  }
  await loader.load();
}

Future<void> _capture(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
  final image = await tester.runAsync(
    () => boundary.toImage(pixelRatio: 2.4),
  );
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  Directory(_out).createSync(recursive: true);
  final path = '$_out/$name.png';
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
  image!.dispose();
  // ignore: avoid_print
  print('WROTE $path');
}

/// Pumps until [finder] is on screen, without pumpAndSettle: the app runs
/// timers of its own and a settle would wait for them.
Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
}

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

/// Closes the pushed screen the way the back button does.
Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // The app probes the books index and the packs on the first frame; with
    // no platform behind them the probe throws. One directory answers both.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => '$_out/support',
        );
    // The test font has no glyphs: a capture taken in it is boxes. Load a
    // real Arabic face under the family the theme falls back to, and the
    // icons' own font, and the pixels are the app's own text.
    await _loadFamily('Roboto', <String>[
      '/usr/share/fonts/truetype/noto/NotoNaskhArabic-Regular.ttf',
    ]);
    await _loadFamily('RobotoLatin', <String>[
      '${Platform.environment['FLUTTER_ROOT'] ?? '/tmp/flutter'}'
          '/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    ]);
    await _loadFamily('MaterialIcons', <String>[
      '${Platform.environment['FLUTTER_ROOT'] ?? '/tmp/flutter'}'
          '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
  });

  testWidgets('the three new screens 1080x1920', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.4;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: _key,
        child: SakinaScreenshotsApp(now: () => DateTime(2026, 12, 31, 12)),
      ),
    );
    await _pumpUntil(tester, find.text('مواقيت اليوم'));

    // The tools row is under the prayer list on home.
    await _dragTo(tester, find.text('الصيام'));
    await tester.ensureVisible(find.text('الصيام'));
    await tester.pump(const Duration(milliseconds: 200));

    // 1) The fasting section, today.
    await tester.tap(find.text('الصيام'));
    await _pumpUntil(tester, find.text('تسجيل النهاردة'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('تسجيل النهاردة'), findsOneWidget);
    await _capture(tester, '01-fasting-today');

    // 2) The same screen at its reminder card.
    await _dragTo(tester, find.text('التذكير'));
    await _capture(tester, '02-fasting-reminder');
    await _back(tester);

    // 3) The zakat calculator, with a cash figure in it.
    await tester.ensureVisible(find.text('الزكاة'));
    await tester.tap(find.text('الزكاة'));
    await _pumpUntil(tester, find.text('الفلوس'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField).first, '600000');
    await tester.pump(const Duration(milliseconds: 200));
    await _capture(tester, '03-zakat-form');

    // 4) The answer, with the gold price the nisab needs.
    await _dragTo(tester, find.text('سعر جرام الذهب عيار ٢٤'));
    await tester.enterText(find.byType(TextField).at(2), '6000');
    await tester.pump(const Duration(milliseconds: 200));
    await _dragTo(tester, find.text('الزكاة الواجبة'));
    await _capture(tester, '04-zakat-result');
    await _back(tester);

    // 5) Home, with the tools row that opens the three screens.
    await _pumpUntil(tester, find.text('أدوات'));
    await _dragTo(tester, find.text('أدوات'));
    await _capture(tester, '05-home-tools');

    // 6) The names of Allah. The row sits just above the bar, so the list
    // scrolls a little further before the tap.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -160));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('الأسماء الحسنى'), warnIfMissed: false);
    await _pumpUntil(tester, find.text(kAsmaNames.first.nameAr));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(kAsmaNames.first.nameAr), findsOneWidget);
    await _capture(tester, '06-asma-grid');

    // 6) One name opened, with its gloss and the source.
    await tester.tap(find.text(kAsmaNames.first.nameAr));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
    await _capture(tester, '07-asma-name');

    // Tear the app down here: its timers would keep the test's event loop
    // busy after the last capture.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 4));
    // ignore: avoid_print
    print('DONE');
  });
}
