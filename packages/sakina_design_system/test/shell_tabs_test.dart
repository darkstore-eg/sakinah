import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

/// The shell's bar is built from the sections a build has, so the same
/// screens sit at different positions in different builds. These tests pin
/// the mapping: a shortcut or a tab must land on its own screen whatever
/// else is in the bar.
const SettingsValues _values = SettingsValues(
  cityName: 'القاهرة',
  use24Hour: false,
  arabicDigits: true,
  methodLabel: 'الهيئة المصرية العامة للمساحة',
  madhabLabel: 'الجمهور (شافعي/مالكي/حنبلي)',
  themeLabel: 'حسب النظام',
  textSizeLabel: 'عادي',
  hijriLabel: 'بدون تعديل',
);

Widget shell({Widget? hadith, Widget? books, Widget? heart}) => MaterialApp(
      theme: sakinaTheme(),
      home: SakinaShell(
        prayers: const [PrayerEntry('الفجر', '٥:٠٠', isNext: true)],
        nextPrayer: 'الفجر',
        nextPrayerTime: '٥:٠٠',
        cityName: 'القاهرة',
        hijriLabel: '١ رمضان ١٤٤٨',
        qiblaBearingDegrees: 136,
        quranScreen: const Text('QURAN-SECTION'),
        hadithScreen: hadith,
        booksScreen: books,
        adhkarScreen: const Text('ADHKAR-SECTION'),
        heartScreen: heart,
        settingsValues: _values,
      ),
    );

/// Which section is showing. The [IndexedStack] keeps every visited section
/// in the tree, so the index is what tells them apart.
int selected(WidgetTester tester) =>
    tester.widget<IndexedStack>(find.byType(IndexedStack)).index!;

Finder inBar(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

/// Goes home through the bar, then taps one of its shortcuts: the home
/// screen is offstage on every other tab, so a shortcut is only tappable
/// from home — which is how a reader reaches it too.
Future<void> tapShortcut(WidgetTester tester, String label) async {
  await tester.tap(inBar('الرئيسية'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ShortcutTile, label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('no books service, no books tab', (tester) async {
    await tester.pumpWidget(shell());
    expect(inBar(kBooksTabLabel), findsNothing);
    expect(inBar('الحديث'), findsNothing);
    // Five sections: home, quran, qibla, adhkar, settings.
    expect(selected(tester), 0);
    expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
        hasLength(5));
  });

  testWidgets('each optional section adds one tab, and nothing renumbers', (
    tester,
  ) async {
    await tester.pumpWidget(shell(hadith: const Text('HADITH-SECTION')));
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
      hasLength(6),
    );
    expect(inBar('الحديث'), findsOneWidget);

    await tester.pumpWidget(
      shell(
        hadith: const Text('HADITH-SECTION'),
        books: const Text('BOOKS-SECTION'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
      hasLength(7),
    );
    expect(inBar(kBooksTabLabel), findsOneWidget);
  });

  testWidgets('the books tab appears on a rebuild, with the same selection', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    await tester.tap(inBar('الأذكار'));
    await tester.pumpAndSettle();
    expect(find.text('ADHKAR-SECTION'), findsOneWidget);
    expect(selected(tester), 3);

    // The address was just set: the shell rebuilds with a new section in
    // the middle of the bar. The reader must stay where they were.
    await tester.pumpWidget(shell(books: const Text('BOOKS-SECTION')));
    await tester.pumpAndSettle();
    expect(inBar(kBooksTabLabel), findsOneWidget);
    expect(find.text('ADHKAR-SECTION'), findsOneWidget);
    expect(selected(tester), 4, reason: 'adhkar now sits one place later');
  });

  testWidgets('the books tab opens the books screen, and only when visited', (
    tester,
  ) async {
    await tester.pumpWidget(shell(books: const Text('BOOKS-SECTION')));
    // Lazy: nothing is built until the reader asks for it.
    expect(find.text('BOOKS-SECTION'), findsNothing);
    await tester.tap(inBar(kBooksTabLabel));
    await tester.pumpAndSettle();
    expect(find.text('BOOKS-SECTION'), findsOneWidget);
    expect(selected(tester), 2, reason: 'home, quran, books');
  });

  testWidgets('the home shortcuts land on their own screens, five tabs', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    expect(find.text('QURAN-SECTION'), findsNothing, reason: 'built lazily');

    await tapShortcut(tester, 'القرآن');
    expect(find.text('QURAN-SECTION'), findsOneWidget);
    expect(selected(tester), 1);

    await tapShortcut(tester, 'القبلة');
    expect(selected(tester), 2);

    await tapShortcut(tester, 'الأذكار');
    expect(find.text('ADHKAR-SECTION'), findsOneWidget);
    expect(selected(tester), 3);

    await tapShortcut(tester, 'الإعدادات');
    expect(selected(tester), 4);
    expect(find.text('الإعدادات'), findsWidgets);
  });

  testWidgets('the home shortcuts still land right with seven tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      shell(
        hadith: const Text('HADITH-SECTION'),
        books: const Text('BOOKS-SECTION'),
      ),
    );
    await tapShortcut(tester, 'القرآن');
    expect(selected(tester), 1);

    await tapShortcut(tester, 'القبلة');
    expect(selected(tester), 4, reason: 'hadith and books sit before qibla');

    await tapShortcut(tester, 'الأذكار');
    expect(find.text('ADHKAR-SECTION'), findsOneWidget);
    expect(selected(tester), 5);

    await tapShortcut(tester, 'الإعدادات');
    expect(selected(tester), 6);
  });

  testWidgets('the heart section adds one tab, just before settings', (
    tester,
  ) async {
    await tester.pumpWidget(shell(heart: const Text('HEART-SECTION')));
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
      hasLength(6),
    );
    expect(inBar('القلب'), findsOneWidget);

    await tester.tap(inBar('القلب'));
    await tester.pumpAndSettle();
    expect(find.text('HEART-SECTION'), findsOneWidget);
    expect(selected(tester), 4, reason: 'home, quran, qibla, adhkar, heart');
  });

  testWidgets('without a heart section there is no tab and no home card', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    expect(inBar('القلب'), findsNothing);
    expect(find.text('مرآة القلب'), findsNothing);
  });

  testWidgets('home names the heart section, and the card opens it', (
    tester,
  ) async {
    // Tall enough for the home list to build the card under the shortcuts.
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(shell(heart: const Text('HEART-SECTION')));
    expect(find.text('مرآة القلب'), findsOneWidget);

    await tester.tap(find.text('مرآة القلب'));
    await tester.pumpAndSettle();
    expect(find.text('HEART-SECTION'), findsOneWidget);
    expect(selected(tester), 4);
  });

  testWidgets('a visited section keeps its state when the bar changes', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    await tapShortcut(tester, 'القرآن');
    final before = tester.element(find.text('QURAN-SECTION'));

    await tester.pumpWidget(shell(books: const Text('BOOKS-SECTION')));
    await tester.pumpAndSettle();
    final after = tester.element(find.text('QURAN-SECTION'));
    // Same element: the section was not rebuilt from scratch, so the
    // parsed mushaf and its controller survive a change in the bar.
    expect(after, same(before));
  });
}
