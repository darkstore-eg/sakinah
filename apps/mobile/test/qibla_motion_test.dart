@Skip(
  'Renders the needle motion to PNG frames, so it needs this machine\'s '
  'fonts and writes files. Run it with: flutter test --run-skipped '
  'test/qibla_motion_test.dart',
)
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_qibla_compass/qibla_compass.dart';

const _key = Key('motion');

/// Where the frames land. Defaults to a scratch directory; set QIBLA_OUT to
/// put them somewhere that survives the run.
final _outDir = Platform.environment['QIBLA_OUT'] ?? '/tmp/qibla-motion';

/// A phone held flat and turned by [yawDegrees], with [noise] microtesla of
/// magnetometer noise, which is what a real sensor adds and what the filter
/// has to hide.
CompassSample _sample(
  double yawDegrees,
  math.Random random, {
  double noise = 0.8,
}) {
  final yaw = yawDegrees * math.pi / 180;
  const field = 48.0;
  double jitter() => (random.nextDouble() - 0.5) * 2 * noise;
  return CompassSample(
    ax: 0.05,
    ay: -0.04,
    az: 9.81,
    mx: -field * math.sin(yaw) + jitter(),
    my: field * math.cos(yaw) + jitter(),
    mz: jitter(),
  );
}

Future<void> _loadFamily(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    loader.addFont(
      Future.value(
        ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer),
      ),
    );
  }
  await loader.load();
}

String? _firstExisting(List<String> paths) {
  for (final path in paths) {
    if (File(path).existsSync()) return path;
  }
  return null;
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
}

void main() {
  setUpAll(() async {
    // flutter_test draws with a glyph-less test font, so a capture taken in it
    // is boxes. Load a real Arabic face under the family the theme asks for,
    // and the icons' own font, and the pixels are the app's own text.
    const arabic = '/usr/share/fonts/truetype/noto/NotoNaskhArabic-Regular.ttf';
    await _loadFamily('Roboto', [arabic]);
    // The dial's own numbers are painted with a TextPainter that names no
    // family, so they take the test environment's default face. Naming it
    // here too is what puts real digits on the dial instead of boxes.
    await _loadFamily('FlutterTest', [arabic]);
    final latin = _firstExisting([
      '/tmp/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      '/tmp/sdk/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    ]);
    if (latin != null) await _loadFamily('RobotoLatin', [latin]);
    final icons = _firstExisting([
      '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      '/tmp/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
    if (icons != null) await _loadFamily('MaterialIcons', [icons]);
  });

  testWidgets('the needle turns with the phone, glides, and holds the qibla', (
    tester,
  ) async {
    Directory(_outDir).createSync(recursive: true);
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const qibla = 136.1;
    final compass = QiblaCompass(calibrationSamples: 1);
    final heading = ValueNotifier<double?>(null);
    addTearDown(heading.dispose);
    final random = math.Random(7);

    await tester.pumpWidget(
      RepaintBoundary(
        key: _key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: sakinaTheme(),
          home: SakinaQiblaScreen(
            qiblaBearingDegrees: qibla,
            compassStatus: CompassStatus.ready,
            headingListenable: heading,
          ),
        ),
      ),
    );

    // The phone turns from 96° to 150° over about two seconds, passing the
    // qibla on the way. Samples land every 66 ms, as they do on the device;
    // frames are captured every 32 ms so the motion reads at 30 fps.
    var elapsed = Duration.zero;
    var frame = 0;
    final headings = <double>[];
    const turnSteps = 120;
    const stillSteps = 45;
    for (var step = 0; step <= turnSteps + stillSteps; step++) {
      final t = math.min(1.0, step / turnSteps);
      // A turn with an ease-in and a small wobble, the way a hand moves, and
      // then the phone held still so the needle can settle on the bearing.
      final turned = 96 + 54 * t + 1.2 * math.sin(t * 9);
      final yaw = step > turnSteps ? 150.0 : turned;
      compass.addSample(_sample(yaw, random), at: elapsed);
      heading.value = compass.headingDegrees;
      if (compass.headingDegrees != null) headings.add(compass.headingDegrees!);
      await tester.pump(const Duration(milliseconds: 16));
      elapsed += const Duration(milliseconds: 16);
      if (step.isEven) {
        await _capture(
          tester,
          '$_outDir/frame-${frame.toString().padLeft(3, '0')}.png',
          2,
        );
        frame++;
      }
    }
    // ignore: avoid_print
    print('CAPTURED $frame frames in $_outDir');

    // What the frames should show, in numbers.
    expect(headings, isNotEmpty);
    expect(headings.first, closeTo(96, 6));
    expect(headings.last, closeTo(150, 3));
    expect(find.text('أنت على القبلة.'), findsNothing);
  });
}
