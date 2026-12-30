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

    test('the prayer, display and notification settings default honestly', () {
      const settings = AppSettings();
      expect(settings.madhab, AsrMadhab.majority);
      expect(settings.theme, ThemePreference.system);
      expect(settings.textSize, TextSizePreference.normal);
      expect(settings.hijriAdjustmentDays, 0);
      expect(settings.adhanPrayers, isEmpty);
      expect(settings.adhanOn, isFalse);
      expect(settings.adhanAlert, AdhanAlert.soundAndVibration);
    });

    test('every setting survives a JSON round trip', () {
      const settings = AppSettings(
        cityId: 'aswan',
        use24Hour: true,
        arabicDigits: false,
        configKey: 'umm_al_qura',
        madhab: AsrMadhab.hanafi,
        theme: ThemePreference.dark,
        textSize: TextSizePreference.extraLarge,
        hijriAdjustmentDays: -1,
        adhanPrayers: {Prayer.fajr, Prayer.isha},
        adhanAlert: AdhanAlert.vibrationOnly,
      );
      expect(AppSettings.fromJson(settings.toJson()), settings);
    });

    test('a record saved by the previous build keeps its values', () {
      final older = AppSettings.fromJson({
        'cityId': 'alexandria',
        'use24Hour': true,
        'arabicDigits': false,
        'configKey': 'karachi',
      });
      expect(older.cityId, 'alexandria');
      expect(older.use24Hour, isTrue);
      expect(older.arabicDigits, isFalse);
      expect(older.configKey, 'karachi');
      expect(older.madhab, AsrMadhab.majority);
      expect(older.adhanPrayers, isEmpty);
    });

    test('garbage in the new fields falls back instead of throwing', () {
      final settings = AppSettings.fromJson({
        'madhab': 'hanbali',
        'theme': 7,
        'textSize': null,
        'hijriAdjustmentDays': 'plus one',
        'adhanPrayers': ['fajr', 'sunrise', 'asr', 3],
        'adhanAlert': {},
      });
      expect(settings.madhab, AsrMadhab.majority);
      expect(settings.theme, ThemePreference.system);
      expect(settings.textSize, TextSizePreference.normal);
      expect(settings.hijriAdjustmentDays, 0);
      expect(settings.adhanPrayers, {Prayer.fajr, Prayer.asr});
      expect(settings.adhanAlert, AdhanAlert.soundAndVibration);
    });

    test('the Hijri correction stays inside what the model accepts', () {
      expect(
        const AppSettings()
            .copyWith(hijriAdjustmentDays: 5)
            .hijriAdjustmentDays,
        1,
      );
      expect(
        const AppSettings()
            .copyWith(hijriAdjustmentDays: -9)
            .hijriAdjustmentDays,
        -1,
      );
      expect(
        AppSettings.fromJson({'hijriAdjustmentDays': 3}).hijriAdjustmentDays,
        1,
      );
    });

    test('withAdhan flips one prayer and leaves the others alone', () {
      const settings = AppSettings(adhanPrayers: {Prayer.fajr});
      final on = settings.withAdhan(Prayer.asr, on: true);
      expect(on.adhanPrayers, {Prayer.fajr, Prayer.asr});
      expect(on.adhanOnFor(Prayer.asr), isTrue);
      final off = on.withAdhan(Prayer.fajr, on: false);
      expect(off.adhanPrayers, {Prayer.asr});
      expect(settings.adhanPrayers, {Prayer.fajr}, reason: 'not mutated');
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

  group('DisplayFormat: one digit setting for every number on screen', () {
    final hijri = HijriDate.fromGregorian(DateTime(2026, 12, 30));
    bool hasAsciiDigit(String value) => RegExp('[0-9]').hasMatch(value);

    test('Arabic-Indic by default, for the clock and the Hijri line both', () {
      final format = DisplayFormat.fromSettings(const AppSettings());
      expect(format.clock(318), '٥:١٨ ص');
      expect(format.hijri(hijri), '٢١ رجب ١٤٤٨ هـ');
      expect(hasAsciiDigit(format.clock(318)), isFalse);
      expect(hasAsciiDigit(format.hijri(hijri)), isFalse);
    });

    test('one setting flips both to Latin digits', () {
      final format = DisplayFormat.fromSettings(
        const AppSettings(arabicDigits: false),
      );
      expect(format.clock(318), '5:18 ص');
      expect(format.hijri(hijri), '21 رجب 1448 هـ');
    });

    test('the clock format and the digits are independent settings', () {
      final format = DisplayFormat.fromSettings(
        const AppSettings(use24Hour: true, arabicDigits: false),
      );
      expect(format.clock(886), '14:46');
      expect(format.hijri(hijri), '21 رجب 1448 هـ');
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
