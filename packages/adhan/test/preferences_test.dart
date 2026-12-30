import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_adhan/sakina_adhan.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';

void main() {
  test('every prayer starts off', () {
    const preferences = AdhanPreferences();
    for (final prayer in adhanPrayers) {
      expect(preferences.isEnabled(prayer), isFalse);
    }
    expect(preferences.anyEnabled, isFalse);
    expect(preferences.summaryAr, 'مقفول');
  });

  test('turning a prayer on leaves the others alone', () {
    final preferences = const AdhanPreferences()
        .withPrayer(Prayer.fajr, true)
        .withPrayer(Prayer.isha, true);
    expect(preferences.isEnabled(Prayer.fajr), isTrue);
    expect(preferences.isEnabled(Prayer.isha), isTrue);
    expect(preferences.isEnabled(Prayer.dhuhr), isFalse);
    expect(preferences.enabledPrayers, [Prayer.fajr, Prayer.isha]);
    expect(preferences.summaryAr, contains('الفجر'));
  });

  test('survives a round trip through storage', () async {
    final store = InMemoryKeyValueStore();
    final preferencesStore = AdhanPreferencesStore(store: store);
    await preferencesStore.save(
      const AdhanPreferences().withPrayer(Prayer.maghrib, true),
    );
    final reloaded = await preferencesStore.load();
    expect(reloaded.isEnabled(Prayer.maghrib), isTrue);
    expect(reloaded.isEnabled(Prayer.fajr), isFalse);
  });

  test('a corrupted record falls back to everything off, not to on', () async {
    final store = InMemoryKeyValueStore({'sakina.adhan.preferences.v1': '{'});
    final preferences = await AdhanPreferencesStore(store: store).load();
    expect(preferences.anyEnabled, isFalse);
  });

  test('the signature changes when a switch changes', () {
    const base = AdhanPreferences();
    expect(base.withPrayer(Prayer.fajr, true).signature, isNot(base.signature));
    expect(
      base.withPrayer(Prayer.fajr, true).signature,
      base.withPrayer(Prayer.fajr, true).signature,
    );
  });
}
