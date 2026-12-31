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

  test('every bundled recording is offered, with its own id', () {
    final bundled = AdhanSound.values.where((s) => s.soundResource != null);
    expect(bundled.length, greaterThanOrEqualTo(4));
    expect(
      bundled.map((s) => s.id).toSet().length,
      bundled.length,
      reason: 'a repeated id would share one channel',
    );
    for (final sound in bundled) {
      expect(sound.playsSound, isTrue, reason: sound.id);
    }
  });

  test('the full adhan is a bundled recording, and it is offered', () {
    expect(AdhanSound.full.soundResource, 'adhan_full_28s');
    expect(AdhanSound.full.playsSound, isTrue);
    expect(AdhanSound.values.map((s) => s.id), contains('full'));
    expect(AdhanSound.fromId('full'), AdhanSound.full);
  });

  test('the sound starts on the short chime, and silent really is silent', () {
    expect(const AdhanPreferences().sound, AdhanSound.chime);
    expect(AdhanSound.chime.playsSound, isTrue);
    expect(AdhanSound.silent.playsSound, isFalse);
  });

  test('the chosen sound survives storage', () async {
    final store = InMemoryKeyValueStore();
    final preferencesStore = AdhanPreferencesStore(store: store);
    await preferencesStore.save(
      const AdhanPreferences().withSound(AdhanSound.silent),
    );
    expect((await preferencesStore.load()).sound, AdhanSound.silent);
  });

  test('an unknown stored sound falls back instead of breaking', () async {
    final store = InMemoryKeyValueStore({
      'sakina.adhan.preferences.v1': '{"sound":"trumpet"}',
    });
    expect(
      (await AdhanPreferencesStore(store: store).load()).sound,
      AdhanSound.chime,
    );
  });

  test('the signature changes when the sound changes', () {
    const base = AdhanPreferences();
    expect(base.withSound(AdhanSound.silent).signature, isNot(base.signature));
  });
}
