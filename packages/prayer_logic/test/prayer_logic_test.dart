import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:test/test.dart';

void main() {
  final date = DateTime(2026, 12, 30);

  PrayerDay cairo({PrayerConfig config = PrayerConfig.egyptian}) =>
      calculatePrayerTimes(
        lat: 30.0444,
        lng: 31.2357,
        date: date,
        utcOffsetMinutes: 120, // Africa/Cairo in December
        config: config,
      );

  group('prayer times (Egyptian method 19.5/17.5)', () {
    test('Cairo 2026-12-30 matches the verified reference table', () {
      final day = cairo();
      expect(day.format(Prayer.fajr), '05:18');
      expect(day.format(Prayer.sunrise), '06:50');
      expect(day.format(Prayer.dhuhr), '11:58');
      expect(day.format(Prayer.asr), '14:46');
      expect(day.format(Prayer.maghrib), '17:05');
      expect(day.format(Prayer.isha), '18:28');
    });

    test('times are strictly ordered for the five contract cities', () {
      const cities = [
        (30.0444, 31.2357), // Cairo
        (31.2001, 29.9187), // Alexandria
        (29.0661, 31.0994), // Beni Suef
        (28.1099, 30.7503), // Minya
        (24.0889, 32.8998), // Aswan
      ];
      for (final (lat, lng) in cities) {
        final day = calculatePrayerTimes(
          lat: lat,
          lng: lng,
          date: date,
          utcOffsetMinutes: 120,
        );
        final ordered = [for (final p in Prayer.values) day.minutes[p]!];
        expect(ordered, ordered.toList()..sort());
      }
    });

    test('Hanafi Asr (factor 2) is later than majority (factor 1)', () {
      final hanafi = cairo(
        config: PrayerConfig.egyptian.copyWith(asrFactor: 2),
      );
      expect(
        hanafi.minutes[Prayer.asr],
        greaterThan(cairo().minutes[Prayer.asr]!),
      );
    });

    test('Umm al-Qura Isha is Maghrib + 90 (120 in Ramadan)', () {
      final day = cairo(config: PrayerConfig.ummAlQura());
      expect(day.minutes[Prayer.isha]! - day.minutes[Prayer.maghrib]!, 90);
      final ramadan = cairo(config: PrayerConfig.ummAlQura(isRamadan: true));
      expect(
        ramadan.minutes[Prayer.isha]! - ramadan.minutes[Prayer.maghrib]!,
        120,
      );
    });

    test('tune_minutes shifts only the tuned prayer', () {
      final tuned = cairo(
        config: PrayerConfig.egyptian.copyWith(tuneMinutes: {Prayer.fajr: 2}),
      );
      expect(tuned.minutes[Prayer.fajr]! - cairo().minutes[Prayer.fajr]!, 2);
      expect(tuned.minutes[Prayer.isha], cairo().minutes[Prayer.isha]);
    });

    test('next prayer skips sunrise and ends after Isha', () {
      final day = cairo();
      expect(day.nextPrayer(12 * 60), Prayer.asr);
      expect(day.nextPrayer(day.minutes[Prayer.fajr]! + 1), Prayer.dhuhr);
      expect(day.nextPrayer(day.minutes[Prayer.isha]! + 1), isNull);
    });

    test('notification key is date+prayer+city_id', () {
      expect(
        cairo().notificationKey(Prayer.fajr, 'cairo'),
        '2026-12-30+fajr+cairo',
      );
    });
  });

  group('Egypt daylight saving (binding offset contract)', () {
    test('offset is +3 in summer, +2 in winter, boundaries exact', () {
      expect(egyptUtcOffsetMinutes(DateTime(2026, 12, 30)), 120);
      expect(egyptUtcOffsetMinutes(DateTime(2026, 7, 15)), 180);
      expect(egyptUtcOffsetMinutes(DateTime(2026, 4, 23)), 120);
      expect(egyptUtcOffsetMinutes(DateTime(2026, 4, 24)), 180);
      expect(egyptUtcOffsetMinutes(DateTime(2026, 10, 29)), 180);
      expect(egyptUtcOffsetMinutes(DateTime(2026, 10, 30)), 120);
      // 2027 boundaries; must hold under TZ=Africa/Cairo and TZ=UTC.
      expect(egyptUtcOffsetMinutes(DateTime(2027, 4, 29)), 120);
      expect(egyptUtcOffsetMinutes(DateTime(2027, 4, 30)), 180);
      expect(egyptUtcOffsetMinutes(DateTime(2027, 10, 28)), 180);
      expect(egyptUtcOffsetMinutes(DateTime(2027, 10, 29)), 120);
    });

    test('same city and date: summer offset shifts every prayer by 1h', () {
      final summerDate = DateTime(2026, 7, 15);
      final withDst = calculatePrayerTimes(
        lat: 30.0444,
        lng: 31.2357,
        date: summerDate,
        utcOffsetMinutes: egyptUtcOffsetMinutes(summerDate),
      );
      final fixedPlus2 = calculatePrayerTimes(
        lat: 30.0444,
        lng: 31.2357,
        date: summerDate,
        utcOffsetMinutes: 120,
      );
      for (final p in Prayer.values) {
        expect(
          withDst.minutes[p]! - fixedPlus2.minutes[p]!,
          60,
          reason: '$p must move exactly one hour under DST',
        );
      }
    });
  });

  group('qibla', () {
    test('Cairo bearing is about 136 degrees', () {
      expect(qiblaBearingDegrees(30.0444, 31.2357), inInclusiveRange(135, 137));
    });

    test('Aswan bearing is about 111 degrees', () {
      expect(qiblaBearingDegrees(24.0889, 32.8998), inInclusiveRange(110, 112));
    });
  });

  group('hijri (islamic-umalqura, local table)', () {
    test('anchor: 2018-09-11 is 1 Muharram 1440', () {
      final h = HijriDate.fromGregorian(DateTime(2018, 9, 11));
      expect((h.year, h.month, h.day), (1440, 1, 1));
    });

    test('2026-12-30 is 21 Rajab 1448', () {
      final h = HijriDate.fromGregorian(date);
      expect((h.year, h.month, h.day), (1448, 7, 21));
      expect(h.monthNameAr, 'رجب');
    });

    // Every date below is read off the Umm al-Qura calendar as published by
    // R.H. van Gent (webspace.science.uu.nl/~gent0113/islam/ummalqura):
    // the "principal days of observance" table gives 1 Muharram, 1 Ramadan,
    // 1 Shawwal and 10 Dhu al-Hijja for each year, and the day pages give the
    // date of any single day. The table shipped in this package was generated
    // from ICU's `islamic-umalqura`, and these are the dates that catch it
    // drifting by a month or a year, which is what a prayer app cannot afford.
    final ummAlQura = <(DateTime, int, int, int)>[
      (DateTime(2025, 6, 26), 1447, 1, 1), // 1 Muharram 1447
      (DateTime(2026, 2, 18), 1447, 9, 1), // 1 Ramadan 1447
      (DateTime(2026, 3, 20), 1447, 10, 1), // 1 Shawwal 1447 (Eid al-Fitr)
      (DateTime(2026, 5, 27), 1447, 12, 10), // 10 Dhu al-Hijja 1447 (Adha)
      (DateTime(2026, 6, 16), 1448, 1, 1), // 1 Muharram 1448
      (DateTime(2026, 12, 10), 1448, 7, 1), // 1 Rajab 1448
      (DateTime(2026, 12, 31), 1448, 7, 22), // 22 Rajab 1448
      (DateTime(2027, 2, 8), 1448, 9, 1), // 1 Ramadan 1448
    ];

    for (final (gregorian, year, month, day) in ummAlQura) {
      test('Umm al-Qura: $gregorian is $day/$month/$year AH', () {
        final h = HijriDate.fromGregorian(gregorian);
        expect((h.year, h.month, h.day), (year, month, day));
      });
    }

    test('the displayed label carries the year and the month name', () {
      final h = HijriDate.fromGregorian(DateTime(2026, 12, 31));
      expect(formatHijriLabel(h, arabicDigits: false), '22 رجب 1448 هـ');
      expect(formatHijriLabel(h), '٢٢ رجب ١٤٤٨ هـ');
    });

    test('manual adjustment shifts by one day only', () {
      expect(HijriDate.fromGregorian(date, adjustmentDays: 1).day, 22);
      expect(HijriDate.fromGregorian(date, adjustmentDays: -1).day, 20);
    });

    test('outside the table throws instead of approximating', () {
      expect(
        () => HijriDate.fromGregorian(DateTime(2010, 1, 1)),
        throwsRangeError,
      );
    });
  });
}
