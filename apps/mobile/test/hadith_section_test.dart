import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_hadith/sakina_hadith.dart';
import 'package:sakina_mobile/main.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_update/sakina_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sakina_mobile/src/hadith_saved_store.dart';

final class _FakeUpdateChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    BundledHadithLibrary? stub,
  }) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _FakeUpdateChecker(),
        settingsStore: MemorySettingsStore(),
        now: () => DateTime(2026, 12, 30, 12),
        hadithLibrary: stub,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('with no dataset the bar offers no hadith tab', (tester) async {
    await pumpApp(tester);
    // A tab that opens on nothing reads as a broken app, so it is not there
    // until the catalog is.
    expect(find.text('الحديث'), findsNothing);
    expect(find.text('القرآن'), findsOneWidget);
    expect(find.text('الإعدادات'), findsOneWidget);
  });

  testWidgets('with a catalog the tab appears by itself and opens', (
    tester,
  ) async {
    await pumpApp(tester, stub: stubLibrary());
    await tester.tap(find.text('الحديث'));
    await tester.pumpAndSettle();
    expect(find.text('الأحاديث النبوية'), findsOneWidget);
    expect(find.text('صحيح البخاري'), findsOneWidget);
    expect(find.textContaining('SAMPLE'), findsNothing);
  });

  testWidgets('the home shortcuts still land on their own screens', (
    tester,
  ) async {
    await pumpApp(tester);
    // The shortcut row numbers the screens as if the hadith section were not
    // there; adding it must not send a shortcut to the wrong screen.
    await tester.tap(find.text('القبلة').first);
    await tester.pumpAndSettle();
    expect(find.text('اتجاه القبلة'), findsOneWidget);
  });

  group('saved hadiths on the device', () {
    testWidgets('ids survive a save and load', (tester) async {
      SharedPreferences.setMockInitialValues({});
      const store = SharedPreferencesHadithSavedStore();
      expect(await store.load(), isEmpty);
      await store.save({'test:1', 'test:3'});
      expect(await store.load(), {'test:1', 'test:3'});
      await store.save({'test:3'});
      expect(await store.load(), {'test:3'});
    });

    testWidgets('the section reads them back on the next launch', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'flutter.hadith.saved.ids': <String>['test:1'],
      });
      const store = SharedPreferencesHadithSavedStore();
      expect(await store.load(), {'test:1'});
    });
  });
}

/// A library that answers with a catalog, so the app can be tested as it
/// will be once the dataset ships.
BundledHadithLibrary stubLibrary() => BundledHadithLibrary(
  load: (path) async => path.endsWith('manifest.json')
      ? jsonEncode({
          'schema_version': 1,
          'dataset_id': 'stub',
          'dataset_version': '1.0.0',
          'generated_at': '2026-12-30T00:00:00.000Z',
          'licences': [
            {
              'source_name': 'sunnah.com',
              'basis': 'اختبار',
              'granted_by': 'اختبار',
              'granted_on': '2026-12-30T00:00:00.000Z',
              'expires_on': null,
              'attribution': 'اختبار',
            },
          ],
          'collections': [
            {
              'id': 'bukhari',
              'name_ar': 'صحيح البخاري',
              'name_source': 'Sahih al Bukhari',
              'hadiths': 1,
              'graded': 0,
              'bytes': 1,
              'books': [
                {
                  'id': 'bukhari-1',
                  'section': 1,
                  'name': 'باب تجريبي',
                  'first': 1,
                  'last': 1,
                  'hadiths': 1,
                  'graded': 0,
                  'bytes': 1,
                  'sha256': '0' * 64,
                },
              ],
            },
          ],
        })
      : null,
);
