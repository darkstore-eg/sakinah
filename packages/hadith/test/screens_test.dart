import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_hadith/sakina_hadith.dart';

import 'fixtures/bundled_library.dart';

Future<void> pumpSection(
  WidgetTester tester, {
  BundledHadithLibrary? library,
  HadithSavedStore? saved,
  void Function(String url)? onOpenSource,
  void Function(String text)? onShare,
}) async {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SakinaHadithSection(
        library: library ?? testLibrary(),
        savedStore: saved ?? MemorySavedStore(),
        onOpenSource: onOpenSource,
        onShare: onShare,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openFirstBook(WidgetTester tester) async {
  await tester.tap(find.text('صحيح البخاري'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('كتاب تجريبي'));
  await tester.pumpAndSettle();
}

/// Opens the first book and its first chapter, where the hadith cards are.
Future<void> openFirstChapter(WidgetTester tester) async {
  await openFirstBook(tester);
  await tester.tap(find.text('باب تجريبي'));
  await tester.pumpAndSettle();
}

void main() {
  group('the section opens on the manifest', () {
    testWidgets('lists the collections and the honest status line', (
      tester,
    ) async {
      await pumpSection(tester);
      expect(find.text('الأحاديث النبوية'), findsOneWidget);
      expect(find.text('صحيح البخاري'), findsOneWidget);
      expect(find.text('3 حديث · 1 مجموعة · 1 كتاب'), findsOneWidget);
      expect(
        find.textContaining('كل حديث هنا حالته «غير متحقَّق منه»'),
        findsOneWidget,
      );
    });

    testWidgets('with no dataset bundled it says so, and does not break', (
      tester,
    ) async {
      await pumpSection(
        tester,
        library: BundledHadithLibrary(load: (_) async => null),
      );
      expect(find.text('المجموعات لسه بتتحمّل'), findsOneWidget);
      expect(find.textContaining('مش مرفقة في النسخة دي'), findsOneWidget);
      expect(find.text('بيانات الأحاديث مش صالحة'), findsNothing);
    });

    testWidgets('a corrupt manifest is reported as a fault', (tester) async {
      await pumpSection(
        tester,
        library: BundledHadithLibrary(load: (_) async => '{ not json'),
      );
      expect(find.text('بيانات الأحاديث مش صالحة'), findsOneWidget);
    });

    testWidgets('a book whose bytes do not match the manifest is refused', (
      tester,
    ) async {
      final library = BundledHadithLibrary(
        load: (path) async => path.endsWith('manifest.json')
            ? manifestPayload()
            : '{"schema_version":1,"dataset_id":"x","dataset_version":"1.0.0",'
                  '"generated_at":"2026-12-30T00:00:00.000Z","licences":[],'
                  '"records":[],"curated_ids":[]}',
      );
      await pumpSection(tester, library: library);
      await tester.tap(find.text('صحيح البخاري'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('كتاب تجريبي'));
      await tester.pumpAndSettle();
      expect(find.text('تعذّر فتح الكتاب'), findsOneWidget);
      expect(find.textContaining('مش مطابقة للفهرس'), findsOneWidget);
    });
  });

  group('browsing', () {
    testWidgets('collection → book → chapter → the whole record', (
      tester,
    ) async {
      await pumpSection(tester);
      await tester.tap(find.text('صحيح البخاري'));
      await tester.pumpAndSettle();
      expect(find.text('3 حديث · أرقام 1–3'), findsOneWidget);

      await tester.tap(find.text('كتاب تجريبي'));
      await tester.pumpAndSettle();
      expect(find.text('2 حديث'), findsOneWidget);
      expect(find.text('باب تجريبي ثانٍ'), findsOneWidget);

      await tester.tap(find.text('باب تجريبي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('نَصٌّ تَجْرِيبِيٌّ أَوَّل، مَشْ حَدِيث.'));
      await tester.pumpAndSettle();

      expect(find.text('الحكم'), findsOneWidget);
      expect(find.text('حكم تجريبي — عالِم تجريبي'), findsOneWidget);
      expect(find.text('المصدر: sunnah.com'), findsOneWidget);
      expect(find.text('https://sunnah.com/bukhari:1'), findsOneWidget);
      expect(find.text('التخريج'), findsOneWidget);
    });

    testWidgets('a record with no grade says the source gives none', (
      tester,
    ) async {
      await pumpSection(tester);
      await openFirstChapter(tester);
      await tester.tap(find.text('نَصٌّ تَجْرِيبِيٌّ ثَانٍ، مَشْ حَدِيث.'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('المصدر مش ذاكر حكمًا لهذا الحديث'),
        findsOneWidget,
      );
    });

    testWidgets('search runs inside the open book and says so', (tester) async {
      await pumpSection(tester);
      await openFirstBook(tester);
      await tester.enterText(find.byKey(const Key('hadith-search')), 'ثالث');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('1 نتيجة لـ«ثالث» في الكتاب ده'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key('hadith-search')),
        'مش موجود',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('مفيش نتائج'), findsOneWidget);
    });
  });

  group('verification', () {
    testWidgets('a NOT_VERIFIED record is never dressed as verified', (
      tester,
    ) async {
      await pumpSection(tester);
      await openFirstChapter(tester);
      await tester.tap(find.text('نَصٌّ تَجْرِيبِيٌّ ثَانٍ، مَشْ حَدِيث.'));
      await tester.pumpAndSettle();
      expect(find.textContaining('غير متحقَّق منه'), findsWidgets);
      expect(find.textContaining('2026-12-30'), findsNothing);
    });
  });

  group('the source link', () {
    testWidgets('falls back to the collection page when the number is not '
        'verified', (tester) async {
      await pumpSection(tester);
      await openFirstChapter(tester);
      await tester.tap(find.text('نَصٌّ تَجْرِيبِيٌّ ثَانٍ، مَشْ حَدِيث.'));
      await tester.pumpAndSettle();
      expect(find.text('https://sunnah.com/bukhari'), findsOneWidget);
      expect(find.text('https://sunnah.com/bukhari:2'), findsNothing);
    });

    testWidgets('opens through the app hook when one is wired', (tester) async {
      String? opened;
      await pumpSection(tester, onOpenSource: (url) => opened = url);
      await openFirstChapter(tester);
      await tester.tap(find.text('نَصٌّ تَجْرِيبِيٌّ أَوَّل، مَشْ حَدِيث.'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('فتح المصدر الأصلي'));
      await tester.pumpAndSettle();
      expect(opened, 'https://sunnah.com/bukhari:1');
    });
  });

  group('about the sources', () {
    testWidgets('names the dataset, the licence and the route', (tester) async {
      await pumpSection(tester);
      await tester.tap(find.text('عن المصادر'));
      await tester.pumpAndSettle();
      expect(find.text('عن مصادر الأحاديث'), findsOneWidget);
      expect(find.textContaining('fawazahmed0/hadith-api'), findsOneWidget);
      expect(find.textContaining('The Unlicense'), findsOneWidget);
      expect(find.textContaining('sunnah.com'), findsWidgets);
      expect(find.textContaining('مراجع شرعي'), findsWidgets);
    });
  });

  group('saved hadiths', () {
    testWidgets('saving persists and shows in المحفوظة', (tester) async {
      final saved = MemorySavedStore();
      await pumpSection(tester, saved: saved);
      await openFirstChapter(tester);
      await tester.tap(find.text('نَصٌّ تَجْرِيبِيٌّ أَوَّل، مَشْ حَدِيث.'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('حفظ الحديث'));
      await tester.pumpAndSettle();
      expect(await saved.load(), {'sunnah.com:bukhari:1'});

      for (var i = 0; i < 4; i++) {
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('المحفوظة'));
      await tester.pumpAndSettle();
      expect(
        find.text('نَصٌّ تَجْرِيبِيٌّ أَوَّل، مَشْ حَدِيث.'),
        findsOneWidget,
      );
    });

    testWidgets('the empty saved list explains itself', (tester) async {
      await pumpSection(tester);
      await tester.tap(find.text('المحفوظة'));
      await tester.pumpAndSettle();
      expect(find.textContaining('مفيش أحاديث محفوظة لسه'), findsOneWidget);
    });
  });

  group('share', () {
    testWidgets('hands over the text with its source link', (tester) async {
      String? shared;
      await pumpSection(tester, onShare: (text) => shared = text);
      await openFirstChapter(tester);
      await tester.tap(find.text('نَصٌّ تَجْرِيبِيٌّ أَوَّل، مَشْ حَدِيث.'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('مشاركة الحديث'));
      await tester.pumpAndSettle();
      expect(shared, contains('https://sunnah.com/bukhari:1'));
      expect(shared, contains('حكم تجريبي — عالِم تجريبي'));
    });
  });
}
