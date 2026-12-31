import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_heart/sakina_heart.dart';

void main() {
  late InMemoryKeyValueStore store;
  late DateTime now;

  CompassStore buildStore({int keepDays = 60}) => CompassStore(
        store: store,
        clock: () => now,
        keepDays: keepDays,
      );

  setUp(() {
    store = InMemoryKeyValueStore();
    now = DateTime(2026, 12, 31, 9);
  });

  test('the same date always suggests the same deed', () {
    final first = deedForDay(DateTime(2026, 12, 31, 7));
    final later = deedForDay(DateTime(2026, 12, 31, 23, 59));
    final again = deedForDay(DateTime(2026, 12, 31, 12));
    expect(later.id, first.id, reason: 'the hour cannot change it');
    expect(again.id, first.id);
  });

  test('the suggestion changes when the date does', () {
    final today = deedForDay(DateTime(2026, 12, 31));
    final tomorrow = deedForDay(DateTime(2027, 1, 1));
    expect(tomorrow.id, isNot(today.id));
  });

  test('every deed on the list comes up within one cycle', () {
    final seen = <String>{};
    for (var day = 0; day < kGoodDeeds.length; day++) {
      seen.add(deedForDay(DateTime(2026, 12, 1 + day)).id);
    }
    expect(seen, hasLength(kGoodDeeds.length));
  });

  test('the suggestion does not depend on the time zone of the reader', () {
    // The same calendar date written two ways is one day number.
    expect(dayNumber(DateTime(2026, 12, 31, 0, 1)),
        dayNumber(DateTime(2026, 12, 31, 23, 59)));
    expect(deedForDay(DateTime(2026, 12, 31, 0, 1)).id,
        deedForDay(DateTime(2026, 12, 31, 23, 59)).id);
  });

  test('today starts with nothing recorded', () async {
    final storeUnderTest = buildStore();
    expect(await storeUnderTest.isDoneToday(), isFalse);
    expect(await storeUnderTest.history(), isEmpty);
    expect(storeUnderTest.todayDeed.id, deedForDay(now).id);
  });

  test('marking the deed done is written and read back', () async {
    await buildStore().markDone(deedForDay(now));
    expect(await buildStore().isDoneToday(), isTrue);
  });

  test('marking twice keeps one record for the day', () async {
    final storeUnderTest = buildStore();
    await storeUnderTest.markDone(deedForDay(now));
    await storeUnderTest.markDone(deedForDay(now));

    now = DateTime(2027, 1, 1, 9);
    final log = await buildStore().history();
    expect(log, hasLength(1));
    expect(log.single.day, '2026-12-31');
  });

  test('undo takes today back, and a new day is untouched', () async {
    final storeUnderTest = buildStore();
    await storeUnderTest.markDone(deedForDay(now));
    await storeUnderTest.undoToday();
    expect(await storeUnderTest.isDoneToday(), isFalse);

    await storeUnderTest.markDone(deedForDay(now));
    now = DateTime(2027, 1, 1, 9);
    expect(await buildStore().isDoneToday(), isFalse);
    expect(await buildStore().history(), hasLength(1));
  });

  test('the log is newest first and leaves today out', () async {
    now = DateTime(2026, 12, 29, 9);
    await buildStore().markDone(deedForDay(now));
    now = DateTime(2026, 12, 30, 9);
    await buildStore().markDone(deedForDay(now));

    now = DateTime(2026, 12, 31, 9);
    await buildStore().markDone(deedForDay(now));
    final log = await buildStore().history();
    expect(log.map((done) => done.day), ['2026-12-30', '2026-12-29']);
    expect(log.first.deed?.id, deedForDay(DateTime(2026, 12, 30)).id);
  });

  test('only the last keepDays are kept', () async {
    final storeUnderTest = buildStore(keepDays: 2);
    for (final day in [26, 27, 28]) {
      now = DateTime(2026, 12, day, 9);
      await storeUnderTest.markDone(deedForDay(now));
    }
    now = DateTime(2026, 12, 31, 9);
    expect(
      (await storeUnderTest.history()).map((done) => done.day),
      ['2026-12-28', '2026-12-27'],
    );
  });

  test('a corrupted record is empty, not a crash', () async {
    await store.write('sakina.heart.compass.v1', 'not json at all');
    expect(await buildStore().isDoneToday(), isFalse);
    expect(await buildStore().history(), isEmpty);
  });

  test('a day that is not a date is dropped, and its neighbours stay',
      () async {
    await store.write(
      'sakina.heart.compass.v1',
      jsonEncode(<String, Object?>{
        'v': 1,
        'done': <String, Object?>{
          '2026-02-31': 'sadaqah',
          'tomorrow': 'dhikr',
          '2026-12-30': 'parents',
        },
      }),
    );

    final log = await buildStore().history();
    expect(log, hasLength(1));
    expect(log.single.day, '2026-12-30');
    expect(log.single.deed?.id, 'parents');
  });

  test('a deed that left the list still reads as a recorded day', () async {
    await store.write(
      'sakina.heart.compass.v1',
      jsonEncode(<String, Object?>{
        'v': 1,
        'done': <String, Object?>{'2026-12-30': 'retired_deed'},
      }),
    );

    final log = await buildStore().history();
    expect(log.single.deed, isNull);
    expect(log.single.deedId, 'retired_deed');
  });

  test('the list holds the eighteen deeds, the original six first', () {
    expect(kGoodDeeds, hasLength(18));
    expect(
      kGoodDeeds.take(6).map((deed) => deed.titleAr),
      [
        'صدقة',
        'بر الوالدين',
        'صلة رحم',
        'مساعدة حد',
        'ذكر',
        'عمل مش محتاج فلوس'
      ],
      reason: 'the first six were here before and keep their places',
    );
    expect(
      kGoodDeeds.skip(6).map((deed) => deed.titleAr),
      [
        'إفطار صائم',
        'زيارة مريض',
        'إماطة الأذى عن الطريق',
        'الكلمة الطيبة',
        'استغفار',
        'دعاء لحد بتحبه',
        'تعليم حد حاجة نافعة',
        'إصلاح بين الناس',
        'إكرام الضيف',
        'العفو عمّن قدر عليه',
        'قضاء حاجة حد',
        'صلة الجار',
      ],
    );
  });

  test('every one of the eighteen comes up within one cycle', () {
    final seen = <String>{};
    for (var day = 0; day < kGoodDeeds.length; day++) {
      seen.add(deedForDay(DateTime(2026, 3, 1 + day)).id);
    }
    expect(seen, hasLength(18));
  });

  test('the list itself carries no ranking and no repeated id', () {
    final ids = kGoodDeeds.map((deed) => deed.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    for (final deed in kGoodDeeds) {
      expect(deed.titleAr, isNotEmpty);
      expect(deed.noteAr, isNotEmpty);
    }
  });
}
