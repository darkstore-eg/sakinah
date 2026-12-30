import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_books_search/sakina_books_search.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_mobile/main.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_update/sakina_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class _FakeUpdateChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

void main() {
  Future<void> pumpApp(WidgetTester tester, {AppSettings? settings}) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _FakeUpdateChecker(),
        settingsStore: MemorySettingsStore(settings),
        now: () => DateTime(2026, 12, 30, 12),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inBar(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  testWidgets('with no service address there is no books tab', (tester) async {
    await pumpApp(tester);
    expect(inBar(kBooksTabLabel), findsNothing);
    // A tab onto a service that is not there is worse than no tab.
    expect(inBar('القرآن'), findsOneWidget);
    expect(inBar('الإعدادات'), findsOneWidget);
  });

  testWidgets('an address in the settings shows the tab and its screen', (
    tester,
  ) async {
    await pumpApp(
      tester,
      settings: const AppSettings(booksServiceUrl: 'https://books.example.org'),
    );
    expect(inBar(kBooksTabLabel), findsOneWidget);
    await tester.tap(inBar(kBooksTabLabel));
    await tester.pumpAndSettle();
    expect(find.text(kBooksSearchTitle), findsWidgets);
    expect(find.text(kBooksSearchDisclaimer), findsOneWidget);
    expect(find.text('دوّر'), findsOneWidget);
  });

  testWidgets(
    'setting the address in settings shows the tab without a restart',
    (tester) async {
      await pumpApp(tester);
      expect(inBar(kBooksTabLabel), findsNothing);

      await tester.tap(inBar('الإعدادات'));
      await tester.pumpAndSettle();
      final row = find.text('خدمة البحث في الكتب');
      await tester.scrollUntilVisible(
        row,
        240,
        scrollable: find
            .descendant(
              of: find.byType(SakinaSettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'https://books.example.org',
      );
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      // No restart: the shell rebuilt with the new section in the bar.
      expect(inBar(kBooksTabLabel), findsOneWidget);
      await tester.tap(inBar(kBooksTabLabel));
      await tester.pumpAndSettle();
      expect(find.text(kBooksSearchDisclaimer), findsOneWidget);
    },
  );

  testWidgets('the advanced row says the section is off when it is', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(inBar('الإعدادات'));
    await tester.pumpAndSettle();
    final row = find.text('خدمة البحث في الكتب');
    await tester.scrollUntilVisible(
      row,
      240,
      scrollable: find
          .descendant(
            of: find.byType(SakinaSettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(row, findsOneWidget);
    expect(find.text('مقفولة'), findsOneWidget);
  });
}
