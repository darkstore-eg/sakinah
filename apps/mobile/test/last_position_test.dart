import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_mobile/main.dart';
import 'package:sakina_mobile/src/last_position_store.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_update/sakina_update.dart';

final class _FakeUpdateChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

final class _MemoryPositionStore implements LastPositionStore {
  _MemoryPositionStore([this.value]);

  LastPosition? value;
  int saves = 0;

  @override
  Future<LastPosition?> load() async => value;

  @override
  Future<void> save(LastPosition position) async {
    value = position;
    saves++;
  }
}

void main() {
  group('the stored position', () {
    test('round-trips through the record written to the device', () {
      const position = LastPosition(tab: 'quran', quranPage: 42, quranSurah: 2);
      final back = LastPosition.fromJson('{"tab":"quran","page":42,"surah":2}');
      expect(back, position);
      expect(back!.toJson(), position.toJson());
    });

    test('a record that is not the shape written here is refused', () {
      expect(LastPosition.fromJson('not json'), isNull);
      expect(LastPosition.fromJson('[]'), isNull);
      expect(LastPosition.fromJson('{"page":42}'), isNull);
      expect(LastPosition.fromJson('{"tab":""}'), isNull);
    });

    test('a first run has no page and no sura', () {
      const position = LastPosition();
      expect(position.tab, LastPosition.homeTab);
      expect(position.quranPage, isNull);
      expect(position.quranSurah, isNull);
    });
  });

  Future<void> pumpApp(WidgetTester tester, LastPositionStore store) async {
    tester.view.physicalSize = const Size(1200, 3600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _FakeUpdateChecker(),
        settingsStore: MemorySettingsStore(),
        lastPositionStore: store,
        now: () => DateTime(2026, 12, 30, 12),
      ),
    );
    for (var frame = 0; frame < 200; frame++) {
      if (tester.any(find.text('مواقيت اليوم'))) break;
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('the app opens on the section it was closed on', (tester) async {
    final store = _MemoryPositionStore(const LastPosition(tab: 'quran'));
    await pumpApp(tester, store);
    await tester.pump();

    // The Quran section, not the home screen: this is what "opens where you
    // left it" has to mean. Read the selected destination, and check the
    // section is the one built and showing — an unvisited section draws an
    // empty box, which is the failure this test exists to catch.
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    final labels = bar.destinations
        .cast<NavigationDestination>()
        .map((destination) => destination.label)
        .toList();
    expect(labels[bar.selectedIndex], 'القرآن');
    expect(find.text('بنفتح المصحف…'), findsOneWidget);
  });

  testWidgets('a first run opens home', (tester) async {
    await pumpApp(tester, _MemoryPositionStore());
    await tester.pumpAndSettle();
    expect(find.text('مواقيت اليوم'), findsOneWidget);
    expect(find.text('ابحث في القرآن كله'), findsNothing);
  });

  testWidgets('moving to another section is written to the device', (
    tester,
  ) async {
    final store = _MemoryPositionStore();
    await pumpApp(tester, store);
    await tester.pumpAndSettle();

    await tester.tap(find.text('القبلة').last);
    await tester.pumpAndSettle();

    expect(store.value?.tab, 'qibla');
    expect(store.saves, greaterThan(0));
  });
}
