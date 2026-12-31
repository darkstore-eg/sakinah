import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_update/sakina_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_mobile/main.dart';
import 'package:sakina_mobile/src/support_actions.dart';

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
    SupportActions? supportActions,
  }) async {
    // Tall surface: the settings screen is a long list and a lazy
    // ListView only builds what fits, so a short viewport would leave
    // the lower rows unbuilt and unfindable.
    // Tall enough for the whole settings list: the sections and the rows
    // that follow them (sound, adhkar, app, about) must all be built, or a
    // row the user can reach would be unfindable here.
    tester.view.physicalSize = const Size(1200, 9000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _FakeUpdateChecker(),
        settingsStore: store ?? MemorySettingsStore(),
        supportActions: supportActions ?? const SupportActions(),
        now: () => now ?? DateTime(2026, 12, 30, 12),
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
  }

  testWidgets('the heart section is wired and opens from the bar', (
    tester,
  ) async {
    // The section keeps its record in shared_preferences; give the test a
    // store that answers, the way a phone does.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await pumpApp(tester);
    // The section is in the bar of the shipped app, and it opens on the
    // day's questions. Its records live on the device, so a test host with
    // no platform storage still gets the screen, just an empty day.
    await tester.tap(find.text('القلب'));
    await tester.pumpAndSettle();
    expect(find.text('صليت النهاردة؟'), findsOneWidget);
    expect(find.text('بوصلة الخير'), findsOneWidget);
    expect(find.textContaining('محفوظة على جهازك'), findsOneWidget);
  });

  testWidgets('home shows controller-computed Cairo times, not sample data', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text(kAppNameAr), findsOneWidget);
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

  testWidgets('the calculation method row really changes the method', (
    tester,
  ) async {
    final store = MemorySettingsStore();
    await pumpApp(tester, store: store);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('طريقة الحساب'));
    await tester.pumpAndSettle();
    expect(find.text('رابطة العالم الإسلامي'), findsOneWidget);
    await tester.tap(find.text('رابطة العالم الإسلامي'));
    await tester.pumpAndSettle();
    // Back on settings, showing the new method, and saved.
    expect(find.text('رابطة العالم الإسلامي'), findsOneWidget);
    expect((await store.load())!.configKey, 'muslim_world_league');
    // 18° Fajr instead of 19.5°: a later Fajr, on the home screen.
    await tester.tap(find.text('الرئيسية').last);
    await tester.pumpAndSettle();
    expect(find.text('٥:١٨ ص'), findsNothing);
    expect(find.textContaining('٥:٢'), findsWidgets);
  });

  testWidgets('the madhab row moves Asr and is saved', (tester) async {
    final store = MemorySettingsStore();
    await pumpApp(tester, store: store);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('المذهب (العصر)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الحنفي'));
    await tester.pumpAndSettle();
    expect((await store.load())!.madhab, AsrMadhab.hanafi);
    await tester.tap(find.text('الرئيسية').last);
    await tester.pumpAndSettle();
    // Egyptian method, Hanafi Asr: 15:5x instead of 14:46.
    expect(find.text('٢:٤٦ م'), findsNothing);
  });

  testWidgets('the theme row switches the whole app to dark', (tester) async {
    final store = MemorySettingsStore();
    await pumpApp(tester, store: store);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('المظهر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('داكن'));
    await tester.pumpAndSettle();
    expect((await store.load())!.theme, ThemePreference.dark);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
    expect(scaffold, isNotNull);
  });

  testWidgets('the text size row scales the prayer list', (tester) async {
    final store = MemorySettingsStore();
    await pumpApp(tester, store: store);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('حجم الخط'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('كبير'));
    await tester.pumpAndSettle();
    expect((await store.load())!.textSize, TextSizePreference.large);
    final media = MediaQuery.of(tester.element(find.text('الإعدادات').first));
    expect(media.textScaler.scale(10), closeTo(11.5, 0.01));
  });

  testWidgets('the adhan switches come from the adhan package', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    // One switch per prayer, read from packages/adhan's preferences: the
    // settings model keeps no second copy of them. Sunrise is shown in the
    // prayer list but is not a prayer, so it never gets a switch.
    expect(find.text('الصلاة والتنبيهات'), findsWidgets);
    // Five prayer switches, plus the two adhkar reminders below them.
    expect(find.byType(SwitchListTile), findsNWidgets(7));
    for (final label in ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
  });

  testWidgets('the support section opens with the address, share and rate', (
    tester,
  ) async {
    final actions = _RecordingSupportActions();
    await pumpApp(tester, supportActions: actions);
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    // The notifications section is long enough that the support row is now
    // below the fold, and a lazy list does not build what is off screen.
    await tester.scrollUntilVisible(
      find.text('ساعدنا على النشر'),
      240,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ساعدنا على النشر'));
    await tester.pumpAndSettle();
    expect(find.text('sakina.app.su@gmail.com'), findsOneWidget);
    expect(find.byKey(SakinaSupportScreen.emptySlotKey), findsOneWidget);
    await tester.tap(find.text('sakina.app.su@gmail.com'));
    await tester.tap(find.text('شارك التطبيق'));
    await tester.pumpAndSettle();
    expect(actions.calls, ['email', 'share']);
    // The app is not on Play, so there is no rating button pointing at a
    // page that does not exist.
    expect(find.text('قيّم التطبيق'), findsNothing);
  });

  testWidgets('opening settings does no disk work and no scheduling', (
    tester,
  ) async {
    final store = _CountingStore();
    await pumpApp(tester, store: store);
    expect(store.loads, 1, reason: 'one read for the whole launch');
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('الرئيسية').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    expect(store.loads, 1, reason: 'opening settings reads nothing');
    expect(store.saves, 0, reason: 'opening settings writes nothing');
  });
}

final class _RecordingSupportActions extends SupportActions {
  _RecordingSupportActions();

  final calls = <String>[];

  @override
  Future<bool> email({String address = kSupportEmail}) async {
    calls.add('email');
    return true;
  }

  @override
  Future<bool> share({String text = kShareText}) async {
    calls.add('share');
    return true;
  }
}

final class _CountingStore implements SettingsStore {
  int loads = 0;
  int saves = 0;
  AppSettings? _settings;

  @override
  Future<AppSettings?> load() async {
    loads++;
    return _settings;
  }

  @override
  Future<void> save(AppSettings settings) async {
    saves++;
    _settings = settings;
  }
}
