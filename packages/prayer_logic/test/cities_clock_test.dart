import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:test/test.dart';

void main() {
  group('prayer clock display', () {
    test('12-hour with Arabic-Indic digits is the Egyptian default', () {
      expect(formatPrayerClock(318), '٥:١٨ ص'); // 05:18
      expect(formatPrayerClock(886), '٢:٤٦ م'); // 14:46
      expect(formatPrayerClock(725), '١٢:٠٥ م'); // 12:05 noon
      expect(formatPrayerClock(5), '١٢:٠٥ ص'); // 00:05 midnight
      expect(formatPrayerClock(0), '١٢:٠٠ ص');
    });

    test('24-hour keeps the same minutes', () {
      expect(formatPrayerClock(318, use24Hour: true), '٠٥:١٨');
      expect(formatPrayerClock(886, use24Hour: true), '١٤:٤٦');
      expect(formatPrayerClock(5, use24Hour: true), '٠٠:٠٥');
      expect(
        formatPrayerClock(886, use24Hour: true, arabicDigits: false),
        '14:46',
      );
    });

    test('digits follow the setting, the time does not change', () {
      expect(formatPrayerClock(318, arabicDigits: false), '5:18 ص');
      expect(toArabicIndicDigits('05:18'), '٠٥:١٨');
      expect(toArabicIndicDigits('136°'), '١٣٦°');
    });
  });

  group('hijri label display', () {
    // 2026-12-30 is 21 Rajab 1448 in the pinned Umm al-Qura table.
    final date = HijriDate.fromGregorian(DateTime(2026, 12, 30));

    test('Arabic-Indic digits are the default, like the clock', () {
      expect(formatHijriLabel(date), '٢١ رجب ١٤٤٨ هـ');
    });

    test('Latin digits on request', () {
      expect(formatHijriLabel(date, arabicDigits: false), '21 رجب 1448 هـ');
      expect(date.toString(), '21 رجب 1448 هـ');
    });

    test('a manual adjustment keeps its sign and follows the same digits', () {
      final adjusted = HijriDate.fromGregorian(
        DateTime(2026, 12, 30),
        adjustmentDays: 1,
      );
      expect(formatHijriLabel(adjusted), contains('+١'));
      expect(formatHijriLabel(adjusted, arabicDigits: false), contains('+1'));
    });
  });

  group('Egypt city pack', () {
    test('ids are unique and every city is in Africa/Cairo', () {
      final ids = egyptCities.map((c) => c.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final city in egyptCities) {
        expect(city.timezoneId, 'Africa/Cairo', reason: city.id);
        expect(city.reviewed, isTrue, reason: city.id);
        expect(city.nameAr.trim(), isNotEmpty, reason: city.id);
        expect(city.lat, inInclusiveRange(22, 32), reason: city.id);
        expect(city.lng, inInclusiveRange(24, 37), reason: city.id);
      }
    });

    test('Cairo keeps the verified reference coordinates', () {
      final cairo = cityById(kDefaultCityId)!;
      expect(cairo.nameAr, 'القاهرة');
      expect(cairo.lat, 30.0444);
      expect(cairo.lng, 31.2357);
    });

    test('an unknown id resolves to null, not to a wrong city', () {
      expect(cityById('atlantis'), isNull);
    });
  });
}
