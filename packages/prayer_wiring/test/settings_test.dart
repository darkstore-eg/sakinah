import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:test/test.dart';

void main() {
  group('AppSettings', () {
    test('defaults are Cairo, 12-hour, Arabic-Indic digits', () {
      const settings = AppSettings();
      expect(settings.cityId, 'cairo');
      expect(settings.use24Hour, isFalse);
      expect(settings.arabicDigits, isTrue);
      expect(settings.configKey, 'egyptian_general_authority_of_survey');
    });

    test('survives a JSON round trip', () {
      const settings = AppSettings(
        cityId: 'alexandria',
        use24Hour: true,
        arabicDigits: false,
      );
      expect(AppSettings.fromJson(settings.toJson()), settings);
    });

    test('a corrupted or partial record falls back to defaults', () {
      expect(
        AppSettings.fromJson({'cityId': 42, 'use24Hour': 'yes'}),
        const AppSettings(),
      );
      expect(AppSettings.fromJson({'cityId': 'luxor'}).cityId, 'luxor');
    });

    test('copyWith changes one field and keeps the rest', () {
      const settings = AppSettings(cityId: 'aswan');
      final changed = settings.copyWith(use24Hour: true);
      expect(changed.cityId, 'aswan');
      expect(changed.use24Hour, isTrue);
    });
  });

  group('store and city resolution', () {
    test('memory store keeps what was saved', () async {
      final store = MemorySettingsStore();
      expect(await store.load(), isNull);
      const settings = AppSettings(cityId: 'suez');
      await store.save(settings);
      expect(await store.load(), settings);
    });

    test('an id that is not in the pack falls back to Cairo', () {
      expect(cityForSettings(const AppSettings(cityId: 'nowhere')).id, 'cairo');
      expect(cityForSettings(const AppSettings(cityId: 'luxor')).id, 'luxor');
    });
  });

  group('cities resolve to computed times', () {
    test('every shipped city computes a full day', () {
      final controller = createPrayerScheduleController();
      final date = DateTime(2026, 12, 30);
      for (final city in egyptCities) {
        final inputs = tryPrayerInputsForCity(city: city, date: date);
        expect(inputs, isNotNull, reason: city.id);
        final day = controller.refresh(inputs!);
        for (final prayer in Prayer.values) {
          expect(day.minutes[prayer], isNotNull, reason: '${city.id}/$prayer');
        }
        // Fajr before Dhuhr before Isha, everywhere in Egypt.
        expect(day.minutes[Prayer.fajr]! < day.minutes[Prayer.dhuhr]!, isTrue);
        expect(day.minutes[Prayer.dhuhr]! < day.minutes[Prayer.isha]!, isTrue);
      }
    });

    test(
      'a zone this tree cannot resolve returns null instead of throwing',
      () {
        const makkah = City(
          id: 'makkah',
          nameAr: 'مكة المكرمة',
          nameEn: 'Makkah',
          governorateAr: 'مكة المكرمة',
          lat: 21.4225,
          lng: 39.8262,
          timezoneId: 'Asia/Riyadh',
          source: 'test fixture',
          reviewed: true,
        );
        expect(
          tryPrayerInputsForCity(city: makkah, date: DateTime(2026, 12, 30)),
          isNull,
        );
        expect(
          tryPrayerInputsForCity(
            city: makkah,
            date: DateTime(2026, 12, 30),
            callerResolvedOffsetMinutes: 180,
          )?.utcOffsetMinutes,
          180,
        );
      },
    );
  });
}
