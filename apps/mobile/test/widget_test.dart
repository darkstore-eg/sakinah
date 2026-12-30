import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

  /// The Hijri line sits in the same Text as the city name, so read the
  /// whole string and look at its digits.
  String hijriLine(WidgetTester tester) => tester
      .widgetList<Text>(find.textContaining('هـ'))
      .map((w) => w.data)
      .whereType<String>()
      .firstWhere((data) => data.contains('هـ'));

  bool hasAsciiDigit(String value) => RegExp('[0-9]').hasMatch(value);

  testWidgets('the Hijri line uses the same digits as the times', (
    tester,
  ) async {
    await pumpApp(tester);
    // Default: Arabic-Indic everywhere, no Latin digits on the home screen.
    expect(find.text('٥:١٨ ص'), findsOneWidget);
    expect(hasAsciiDigit(hijriLine(tester)), isFalse);
    expect(hijriLine(tester), contains('هـ'));
  });

  testWidgets('picking Latin digits moves the times and the Hijri line', (
    tester,
  ) async {
    await pumpApp(
      tester,
      store: MemorySettingsStore(const AppSettings(arabicDigits: false)),
    );
    expect(find.text('5:18 ص'), findsOneWidget);
    expect(hasAsciiDigit(hijriLine(tester)), isTrue);
    expect(hijriLine(tester), contains('هـ'));
  });

  testWidgets('the digits row toggles both together', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    expect(find.text('عربي ٠١٢٣'), findsOneWidget);
    await tester.tap(find.text('الأرقام'));
    await tester.pumpAndSettle();
    expect(find.text('لاتيني 0123'), findsOneWidget);
    await tester.tap(find.text('الرئيسية').last);
    await tester.pumpAndSettle();
    expect(find.text('5:18 ص'), findsOneWidget);
    expect(find.text('٥:١٨ ص'), findsNothing);
    expect(hasAsciiDigit(hijriLine(tester)), isTrue);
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
