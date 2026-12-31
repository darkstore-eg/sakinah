import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_heart/sakina_heart.dart';

void main() {
  late InMemoryKeyValueStore store;
  late DateTime now;

  MirrorStore buildStore({int keepDays = 60}) => MirrorStore(
        store: store,
        clock: () => now,
        keepDays: keepDays,
      );

  setUp(() {
    store = InMemoryKeyValueStore();
    now = DateTime(2026, 12, 31, 9);
  });

  test('today starts with no answers at all', () async {
    final entry = await buildStore().loadToday();
    expect(entry.day, '2026-12-31');
    expect(entry.prayed, isNull);
    expect(entry.quran, isNull);
    expect(entry.dhikr, isNull);
    expect(entry.improve, isNull);
    expect(entry.isEmpty, isTrue);
    expect(await buildStore().loadAll(), isEmpty);
  });

  test('an answer is written and read back by a fresh store', () async {
    await buildStore().answer(MirrorQuestion.prayer, true);

    final reloaded = await buildStore().loadToday();
    expect(reloaded.prayed, isTrue);
    expect(reloaded.quran, isNull, reason: 'only the answered question');
  });

  test('"not today" is an answer, not an empty day', () async {
    await buildStore().answer(MirrorQuestion.quran, false);

    final reloaded = await buildStore().loadToday();
    expect(reloaded.quran, isFalse);
    expect(reloaded.isEmpty, isFalse);
    expect(await buildStore().history(), isEmpty, reason: 'it is today');
  });

  test('a null answer clears the question again', () async {
    final storeUnderTest = buildStore();
    await storeUnderTest.answer(MirrorQuestion.dhikr, true);
    final cleared = await storeUnderTest.answer(MirrorQuestion.dhikr, null);

    expect(cleared.dhikr, isNull);
    expect(cleared.isEmpty, isTrue);
    expect(await buildStore().loadAll(), isEmpty, reason: 'nothing to keep');
  });

  test('the improvement choice is kept, changed and cleared', () async {
    final storeUnderTest = buildStore();
    await storeUnderTest.setImprove('quran_daily');
    expect((await buildStore().loadToday()).improve, 'quran_daily');

    await storeUnderTest.setImprove('parents');
    expect((await buildStore().loadToday()).improve, 'parents');

    await storeUnderTest.setImprove(null);
    expect((await buildStore().loadToday()).improve, isNull);
  });

  test('a new day starts empty and yesterday stays in the log', () async {
    await buildStore().answer(MirrorQuestion.prayer, true);
    await buildStore().setImprove('sadaqah');

    now = DateTime(2027, 1, 1, 0, 5);
    final today = await buildStore().loadToday();
    expect(today.day, '2027-01-01');
    expect(today.prayed, isNull);

    final log = await buildStore().history();
    expect(log, hasLength(1));
    expect(log.single.day, '2026-12-31');
    expect(log.single.prayed, isTrue);
    expect(log.single.improve, 'sadaqah');
  });

  test('the log is newest first and leaves today out', () async {
    await buildStore().answer(MirrorQuestion.prayer, true);
    now = DateTime(2026, 12, 30, 9);
    await buildStore().answer(MirrorQuestion.quran, false);
    now = DateTime(2026, 12, 29, 9);
    await buildStore().answer(MirrorQuestion.dhikr, true);

    now = DateTime(2026, 12, 31, 9);
    await buildStore().answer(MirrorQuestion.prayer, true);
    final log = await buildStore().history();
    expect(log.map((entry) => entry.day), ['2026-12-30', '2026-12-29']);
  });

  test('only the last keepDays are kept', () async {
    final storeUnderTest = buildStore(keepDays: 2);
    for (final day in [26, 27, 28]) {
      now = DateTime(2026, 12, day, 9);
      await storeUnderTest.answer(MirrorQuestion.prayer, true);
    }
    now = DateTime(2026, 12, 31, 9);
    final log = await storeUnderTest.history();
    expect(log.map((entry) => entry.day), ['2026-12-28', '2026-12-27']);
  });

  test('a corrupted record is empty, not a crash', () async {
    await store.write('sakina.heart.mirror.v1', '{not json');
    final entry = await buildStore().loadToday();
    expect(entry.isEmpty, isTrue);
    expect(entry.day, '2026-12-31');
  });

  test('a day that is not a date is dropped, and its neighbours stay',
      () async {
    await store.write(
      'sakina.heart.mirror.v1',
      jsonEncode(<String, Object?>{
        'v': 1,
        'days': <String, Object?>{
          '2026-02-31': <String, Object?>{'day': '2026-02-31', 'prayed': true},
          'yesterday': <String, Object?>{'day': 'yesterday', 'quran': true},
          '2026-12-30': <String, Object?>{'day': '2026-12-30', 'dhikr': true},
        },
      }),
    );

    final log = await buildStore().history();
    expect(log, hasLength(1));
    expect(log.single.day, '2026-12-30');
    expect(log.single.dhikr, isTrue);
  });

  test('an improvement id this build does not know is dropped', () async {
    await store.write(
      'sakina.heart.mirror.v1',
      jsonEncode(<String, Object?>{
        'v': 1,
        'days': <String, Object?>{
          '2026-12-30': <String, Object?>{
            'day': '2026-12-30',
            'prayed': true,
            'improve': 'retired_option',
          },
        },
      }),
    );

    final log = await buildStore().history();
    expect(log.single.prayed, isTrue);
    expect(log.single.improve, isNull);
  });

  test('a record with no days key reads as empty', () async {
    await store.write(
        'sakina.heart.mirror.v1', jsonEncode(<String, Object?>{'v': 1}));
    expect(await buildStore().loadAll(), isEmpty);
  });
}
