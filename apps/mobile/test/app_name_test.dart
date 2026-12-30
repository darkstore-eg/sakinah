import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_update/sakina_update.dart';

import 'package:sakina_mobile/main.dart';

final class _FakeUpdateChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

/// The name as codepoints, so a silent normalisation cannot pass: NFC/NFD
/// round-trips, editors that strip combining marks, or a copy-paste that
/// drops the kasra would all still compare equal as strings in some tools.
const _expected = <int>[
  0x633, // س
  0x64e, // fatha
  0x643, // ك
  0x650, // kasra
  0x64a, // ي
  0x646, // ن
  0x64e, // fatha
  0x629, // ة
];

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('the app name carries its diacritics', () {
    test('kAppNameAr is سَ كِ ي نَ ة, letter and mark in that order', () {
      expect(kAppNameAr.runes.toList(), _expected);
      expect(kAppNameAr.length, 8, reason: 'combining marks are characters');
    });

    test('Android shows the same name under the icon', () {
      final manifest = _read('android/app/src/main/AndroidManifest.xml');
      final label = RegExp(r'android:label="([^"]*)"').firstMatch(manifest);
      expect(label?.group(1), kAppNameAr);
    });

    test('iOS shows the same name, and keeps the technical name apart', () {
      final plist = _read('ios/Runner/Info.plist');
      final display = RegExp(
        r'<key>CFBundleDisplayName</key>\s*<string>([^<]*)</string>',
      ).firstMatch(plist);
      expect(display?.group(1), kAppNameAr);
      final bundle = RegExp(
        r'<key>CFBundleName</key>\s*<string>([^<]*)</string>',
      ).firstMatch(plist);
      // CFBundleName is not the display name: it stays the technical id.
      expect(bundle?.group(1), 'sakina_mobile');
    });

    test('the installable web app is named the same, not sakina_web', () {
      final manifest =
          jsonDecode(_read('../web/web/manifest.json')) as Map<String, Object?>;
      expect(manifest['name'], kAppNameAr);
      expect(manifest['short_name'], kAppNameAr);
      final html = _read('../web/web/index.html');
      expect(html, contains('<title>$kAppNameAr</title>'));
      expect(
        html,
        contains('apple-mobile-web-app-title" content="$kAppNameAr"'),
      );
      expect(html, isNot(contains('sakina_web')));
    });

    testWidgets('the home screen shows it as written', (tester) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        SakinaApp(
          updateChecker: _FakeUpdateChecker(),
          settingsStore: MemorySettingsStore(),
          now: () => DateTime(2026, 12, 30, 12),
        ),
      );
      // The home screen itself, not just a settled frame: the loading screen
      // carries the app name too, so settling alone can pass before the home
      // screen ever appears. Frames decide this, not a longer timeout.
      for (var frame = 0; frame < 200; frame++) {
        if (tester.any(find.text('مواقيت اليوم'))) break;
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('مواقيت اليوم'), findsOneWidget);
      final titles = tester
          .widgetList<Text>(find.text(kAppNameAr))
          .map((t) => t.data)
          .toList();
      expect(titles, isNotEmpty);
      expect(titles.first!.runes.toList(), _expected);
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.title, kAppNameAr);
    });
  });
}
