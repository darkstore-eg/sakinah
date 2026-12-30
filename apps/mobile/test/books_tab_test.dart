import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
  Future<void> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _FakeUpdateChecker(),
        settingsStore: MemorySettingsStore(),
        now: () => DateTime(2026, 12, 30, 12),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inBar(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  testWidgets('the books tab is offered only when the index is open', (
    tester,
  ) async {
    // In a test there is no sqlite3 library to open the index with, so this
    // is the "no index" build: no tab, and no tab onto nothing.
    await pumpApp(tester);
    expect(inBar(kBooksTabLabel), findsNothing);
    expect(inBar('القرآن'), findsOneWidget);
  });

  testWidgets('settings has no address row for a reader to meet', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(inBar('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('خدمة البحث في الكتب'), findsNothing);
  });
}
