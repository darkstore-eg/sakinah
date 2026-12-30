import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_core/sakina_core.dart';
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

/// Cairo 2026-12-30, Egyptian method: Fajr 05:18, Asr 14:46 — the
/// verified prayer_logic reference table. Displayed for an Egyptian
/// reader: 12-hour clock, Arabic-Indic digits.
void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    SettingsStore? store,
    DateTime? now,
  }) async {
    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _FakeUpdateChecker(),
        settingsStore: store ?? MemorySettingsStore(),
        now: () => now ?? DateTime(2026, 12, 30, 12),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('home shows controller-computed Cairo times, not sample data', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('سَكينة'), findsOneWidget);
    expect(find.text('مواقيت اليوم'), findsOneWidget);
    expect(find.text('٥:١٨ ص'), findsOneWidget);
    expect(find.text('٢:٤٦ م'), findsWidgets);
    expect(find.text('العصر'), findsWidgets);
  });

  testWidgets('clock format setting switches the displayed times to 24h', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    expect(find.text('١٢ ساعة (ص/م)'), findsOneWidget);
    await tester.tap(find.text('صيغة الوقت'));
    await tester.pumpAndSettle();
    expect(find.text('٢٤ ساعة'), findsOneWidget);
    await tester.tap(find.text('الرئيسية').last);
    await tester.pumpAndSettle();
    expect(find.text('٠٥:١٨'), findsOneWidget);
    expect(find.text('٥:١٨ ص'), findsNothing);
  });

  testWidgets('city picker changes the city and is saved for next launch', (
    tester,
  ) async {
    final store = MemorySettingsStore();
    await pumpApp(tester, store: store);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('المدينة'));
    await tester.pumpAndSettle();
    expect(find.text('اختيار المدينة'), findsOneWidget);
    await tester.tap(find.text('الإسكندرية').last);
    await tester.pumpAndSettle();
    expect(find.text('الإسكندرية'), findsWidgets);
    expect((await store.load())!.cityId, 'alexandria');
  });

  testWidgets('a stored city is used on the next launch', (tester) async {
    await pumpApp(
      tester,
      store: MemorySettingsStore(const AppSettings(cityId: 'alexandria')),
    );
    expect(find.textContaining('الإسكندرية'), findsWidgets);
    expect(find.textContaining('القاهرة'), findsNothing);
  });

  testWidgets('a control with no destination says it is not ready', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('طريقة الحساب'));
    await tester.pump();
    expect(find.textContaining('لسه مش جاهز'), findsOneWidget);
  });
}
