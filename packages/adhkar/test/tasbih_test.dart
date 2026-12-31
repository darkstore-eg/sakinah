import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_adhkar/sakina_adhkar.dart';

void main() {
  late InMemoryKeyValueStore store;
  late TasbihStore tasbih;

  setUp(() {
    store = InMemoryKeyValueStore();
    tasbih = TasbihStore(store: store);
  });

  test('a fresh counter starts at zero, on سبحان الله, aimed at 33', () async {
    final state = await tasbih.load();
    expect(state.dhikr, TasbihDhikr.subhanAllah);
    expect(state.count, 0);
    expect(state.target, 33);
    expect(state.reachedTarget, isFalse);
  });

  test('a tap is saved, so it survives the next session', () async {
    await tasbih.tap();
    await tasbih.tap();

    // A new store over the same values is what a restart looks like.
    final reopened = TasbihStore(store: store);
    expect((await reopened.load()).count, 2);
  });

  test('every dhikr keeps its own count', () async {
    await tasbih.tap();
    await tasbih.tap();
    await tasbih.select(TasbihDhikr.alhamdulillah);
    await tasbih.tap();

    var state = await tasbih.load();
    expect(state.dhikr, TasbihDhikr.alhamdulillah);
    expect(state.count, 1);

    state = await tasbih.select(TasbihDhikr.subhanAllah);
    expect(state.count, 2);
  });

  test('reset clears the dhikr showing now and leaves the others', () async {
    await tasbih.tap();
    await tasbih.select(TasbihDhikr.allahuAkbar);
    await tasbih.tap();
    await tasbih.reset();

    expect((await tasbih.load()).count, 0);
    expect((await tasbih.select(TasbihDhikr.subhanAllah)).count, 1);
  });

  test('the target can be 33, 100, or nothing at all', () async {
    expect((await tasbih.setTarget(100)).target, 100);
    expect((await tasbih.setTarget(null)).target, isNull);
    expect((await tasbih.setTarget(33)).target, 33);
    expect(tasbihTargets, [33, 100]);
  });

  test('reaching the target is reported and counting goes on', () async {
    var state = await tasbih.setTarget(33);
    for (var i = 0; i < 33; i++) {
      state = await tasbih.tap();
    }
    expect(state.count, 33);
    expect(state.reachedTarget, isTrue);

    state = await tasbih.tap();
    expect(state.count, 34);
    expect(state.reachedTarget, isTrue);
  });

  test('with no target nothing is ever "reached"', () async {
    await tasbih.setTarget(null);
    final state = await tasbih.tap();
    expect(state.reachedTarget, isFalse);
  });

  test('an unreadable record opens a fresh counter instead of throwing',
      () async {
    await store.write('sakina.tasbih.v1', 'not json');
    expect((await tasbih.load()).count, 0);

    await store.write('sakina.tasbih.v1', jsonEncode({'counts': 'oops'}));
    expect((await tasbih.load()).count, 0);
  });

  test('an unknown dhikr id and a zero target fall back safely', () async {
    await store.write(
      'sakina.tasbih.v1',
      jsonEncode({
        'dhikr': 'not_a_dhikr',
        'target': 0,
        'counts': {'subhan_allah': 7},
      }),
    );
    final state = await tasbih.load();
    expect(state.dhikr, TasbihDhikr.subhanAllah);
    expect(state.count, 7);
    expect(state.target, isNull);
  });
}
