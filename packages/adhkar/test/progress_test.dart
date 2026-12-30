import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_adhkar/sakina_adhkar.dart';

const _dhikr = Dhikr(
  id: '01-01',
  text: 'سبحان الله وبحمده',
  count: 3,
  reference: 'مسلم',
);

const _other = Dhikr(
  id: '01-02',
  text: 'لا إله إلا الله',
  count: 1,
  reference: 'البخاري',
);

const _category = AdhkarCategory(
  id: '01',
  title: 'باب',
  items: [_dhikr, _other],
);

void main() {
  late InMemoryKeyValueStore store;
  late DateTime now;

  AdhkarProgressStore buildStore() => AdhkarProgressStore(
        store: store,
        clock: () => now,
      );

  setUp(() {
    store = InMemoryKeyValueStore();
    now = DateTime(2026, 12, 30, 9);
  });

  test('starts empty for today', () async {
    final progress = await buildStore().load();
    expect(progress.day, '2026-12-30');
    expect(progress.tapsFor(_dhikr.id), 0);
    expect(progress.isComplete(_dhikr), isFalse);
  });

  test('counts a tap and persists it', () async {
    final storeUnderTest = buildStore();
    await storeUnderTest.tap(_dhikr);
    await storeUnderTest.tap(_dhikr);

    final reloaded = await buildStore().load();
    expect(reloaded.tapsFor(_dhikr.id), 2);
    expect(reloaded.isComplete(_dhikr), isFalse);
  });

  test('stops at the repeat count the book gives', () async {
    final storeUnderTest = buildStore();
    for (var i = 0; i < 10; i++) {
      await storeUnderTest.tap(_dhikr);
    }
    final progress = await buildStore().load();
    expect(progress.tapsFor(_dhikr.id), 3);
    expect(progress.isComplete(_dhikr), isTrue);
  });

  test('a new day starts the counter again', () async {
    final storeUnderTest = buildStore();
    await storeUnderTest.tap(_dhikr);
    await storeUnderTest.tap(_dhikr);

    now = DateTime(2026, 12, 31, 0, 5);
    final tomorrow = await buildStore().load();
    expect(tomorrow.day, '2026-12-31');
    expect(tomorrow.tapsFor(_dhikr.id), 0);
  });

  test('the category completes when every dhikr is done', () async {
    final storeUnderTest = buildStore();
    for (var i = 0; i < 3; i++) {
      await storeUnderTest.tap(_dhikr);
    }
    await storeUnderTest.tap(_other);
    final progress = await buildStore().load();
    expect(progress.completedIn(_category), 2);
    expect(progress.isCategoryComplete(_category), isTrue);
  });

  test('resetting a category clears only its dhikr', () async {
    final storeUnderTest = buildStore();
    await storeUnderTest.tap(_dhikr);
    await storeUnderTest.tap(_other);
    final after = await storeUnderTest.resetCategory(_category);
    expect(after.tapsFor(_dhikr.id), 0);
    expect(after.tapsFor(_other.id), 0);
    expect((await buildStore().load()).taps, isEmpty);
  });

  test('a corrupted record is treated as empty, not as a crash', () async {
    await store.write('sakina.adhkar.progress.v1', '{not json');
    final progress = await buildStore().load();
    expect(progress.taps, isEmpty);
    expect(progress.day, '2026-12-30');
  });

  test('a record from another day is ignored, not merged', () async {
    await store.write(
      'sakina.adhkar.progress.v1',
      jsonEncode(<String, Object?>{
        'day': '2026-01-01',
        'taps': <String, int>{_dhikr.id: 2},
      }),
    );
    final progress = await buildStore().load();
    expect(progress.tapsFor(_dhikr.id), 0);
  });
}
