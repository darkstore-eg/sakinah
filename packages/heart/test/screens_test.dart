import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_heart/sakina_heart.dart';

void main() {
  late InMemoryKeyValueStore storage;
  late DateTime now;

  MirrorStore mirrorStore() => MirrorStore(store: storage, clock: () => now);
  CompassStore compassStore() => CompassStore(store: storage, clock: () => now);

  setUp(() {
    storage = InMemoryKeyValueStore();
    now = DateTime(2026, 12, 31, 9);
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    // Tall surface: the screen is one long list, and a lazy ListView only
    // builds what fits.
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: sakinaTheme(),
        home: HeartDailyScreen(
          mirrorStore: mirrorStore(),
          compassStore: compassStore(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the screen asks the day and shows the deed, with no score', (
    tester,
  ) async {
    await pumpScreen(tester);

    expect(find.text('صليت النهاردة؟'), findsOneWidget);
    expect(find.text('قرأت من القرآن؟'), findsOneWidget);
    expect(find.text('ذكرت الله؟'), findsOneWidget);
    expect(find.text('العبادة اللي عايز تحسنها بكرة'), findsOneWidget);
    expect(find.text(deedForDay(now).titleAr), findsOneWidget);
    expect(find.textContaining('محفوظة على جهازك'), findsOneWidget);

    // The section opens with its own line, and the deed card carries the
    // one line that says what the suggestion is and is not.
    expect(find.text(kHeartIntroAr), findsOneWidget);
    expect(find.text(kDeedLineAr), findsOneWidget);

    // Nothing on this screen is a score, a streak or a comparison.
    expect(find.textContaining('٪'), findsNothing);
    expect(find.textContaining('درجة'), findsNothing);
    expect(find.textContaining('نسبة'), findsNothing);
  });

  testWidgets('one tap answers, and a second tap takes it back',
      (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('أيوه').at(0));
    await tester.pumpAndSettle();
    expect((await mirrorStore().loadToday()).prayed, isTrue);

    await tester.tap(find.text('أيوه').at(0));
    await tester.pumpAndSettle();
    expect((await mirrorStore().loadToday()).prayed, isNull);
  });

  testWidgets('"not today" is recorded as a no, not as a failure', (
    tester,
  ) async {
    await pumpScreen(tester);

    await tester.tap(find.text('مش النهاردة').at(2));
    await tester.pumpAndSettle();

    final entry = await mirrorStore().loadToday();
    expect(entry.dhikr, isFalse);
    expect(entry.prayed, isNull, reason: 'the other questions stay alone');
  });

  testWidgets('the improvement choice is one tap, and clears on a second', (
    tester,
  ) async {
    await pumpScreen(tester);

    await tester.tap(find.text('ورد قرآن يومي'));
    await tester.pumpAndSettle();
    expect((await mirrorStore().loadToday()).improve, 'quran_daily');

    await tester.tap(find.text('ورد قرآن يومي'));
    await tester.pumpAndSettle();
    expect((await mirrorStore().loadToday()).improve, isNull);
  });

  testWidgets('the deed is recorded with one tap and can be taken back', (
    tester,
  ) async {
    await pumpScreen(tester);

    await tester.tap(find.text('عملته'));
    await tester.pumpAndSettle();
    expect(await compassStore().isDoneToday(), isTrue);
    expect(find.text('تسجّل'), findsOneWidget);

    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(await compassStore().isDoneToday(), isFalse);
    expect(find.text('عملته'), findsOneWidget);
  });

  testWidgets('a past day shows in the log with what was answered', (
    tester,
  ) async {
    final yesterday = DateTime(2026, 12, 30, 20);
    final mirrorYesterday = MirrorStore(store: storage, clock: () => yesterday);
    await mirrorYesterday.answer(MirrorQuestion.prayer, true);
    await mirrorYesterday.answer(MirrorQuestion.quran, false);
    await mirrorYesterday.setImprove('sadaqah');
    final compassYesterday = CompassStore(
      store: storage,
      clock: () => yesterday,
    );
    final deed = deedForDay(yesterday);
    await compassYesterday.markDone(deed);

    await pumpScreen(tester);

    expect(find.text(dayLabelAr(yesterday)), findsOneWidget);
    expect(find.text('صلاة'), findsOneWidget);
    expect(find.text('قرآن'), findsOneWidget);
    expect(find.text('✓ ${deed.titleAr}'), findsOneWidget);
  });

  testWidgets('an empty log says so instead of showing an empty box', (
    tester,
  ) async {
    await pumpScreen(tester);

    expect(find.textContaining('لسه مفيش أيام مسجّلة'), findsOneWidget);
  });

  testWidgets('the screen opens even when the store cannot read', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: sakinaTheme(),
        home: HeartDailyScreen(
          mirrorStore: MirrorStore(store: _BrokenStore(), clock: () => now),
          compassStore: CompassStore(store: _BrokenStore(), clock: () => now),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('صليت النهاردة؟'), findsOneWidget);
    expect(find.text(deedForDay(now).titleAr), findsOneWidget);
  });
}

/// A store whose device answers nothing: the section must still open.
final class _BrokenStore implements KeyValueStore {
  @override
  Future<String?> read(String key) async => throw StateError('no storage');

  @override
  Future<void> write(String key, String value) async =>
      throw StateError('no storage');

  @override
  Future<void> remove(String key) async => throw StateError('no storage');
}
