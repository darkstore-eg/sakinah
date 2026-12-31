import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_home_widget/sakina_home_widget.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

/// Cairo, 2026-12-30 12:00 — the reference day the rest of the repo uses
/// (Fajr 05:18, Asr 14:46 in the verified prayer_logic table).
final _now = DateTime(2026, 12, 30, 12);

WidgetPayload _payload({AppSettings settings = const AppSettings()}) =>
    buildWidgetPayload(settings: settings, now: _now)!;

void main() {
  group('the record the widget receives', () {
    test('covers the coming weeks, one entry per day, in order', () {
      final payload = _payload();
      expect(payload.days, hasLength(kWidgetPayloadDays));
      expect(payload.days.first.isoDate, '2026-12-30');
      expect(payload.days[1].isoDate, '2026-12-31');
      // Across a month end: the 40th day is 2027-02-07, not a 31st of anything.
      expect(payload.days.last.isoDate, '2027-02-07');
      expect(payload.cityName, 'القاهرة');
    });

    test('carries the app\'s own times and the app\'s own formatting', () {
      final day = _payload().days.first;
      // Minutes are what the widget compares; the strings are what it shows.
      expect(day.minutes[Prayer.fajr], 318);
      expect(day.minutes[Prayer.asr], 886);
      expect(day.clocks[Prayer.fajr], '٥:١٨ ص');
      expect(day.clocks[Prayer.asr], '٢:٤٦ م');
      // 2026-12-30 is 21 Rajab 1448 in the pinned Umm al-Qura table the
      // whole repo uses (prayer_logic/test/prayer_logic_test.dart).
      expect(day.hijriLabel, '٢١ رجب ١٤٤٨ هـ');
    });

    test(
      'the Hijri line turns over with the date, and it is the app\'s own',
      () {
        final payload = _payload();
        expect(payload.days.first.isoDate, '2026-12-30');
        expect(payload.days.first.hijriLabel, '٢١ رجب ١٤٤٨ هـ');
        expect(payload.days[1].isoDate, '2026-12-31');
        expect(payload.days[1].hijriLabel, '٢٢ رجب ١٤٤٨ هـ');
        // Not a second calculation: exactly the call the home screen makes.
        expect(
          payload.days[1].hijriLabel,
          DisplayFormat.fromSettings(const AppSettings())
              .hijri(HijriDate.fromGregorian(DateTime(2026, 12, 31))),
        );
      },
    );

    test('follows the settings the person chose, not the defaults', () {
      const settings = AppSettings(use24Hour: true, arabicDigits: false);
      final day = _payload(settings: settings).days.first;
      expect(day.clocks[Prayer.fajr], '05:18');
      expect(day.clocks[Prayer.asr], '14:46');
      expect(day.hijriLabel, '21 رجب 1448 هـ');
      expect(day.ayahReference, isNot(contains('٥')));
    });

    test('a Hijri adjustment reaches the widget too', () {
      const settings = AppSettings(hijriAdjustmentDays: 1);
      expect(
        _payload(settings: settings).days.first.hijriLabel,
        contains('+١'),
      );
    });

    test('every day carries all five prayers, and no sunrise', () {
      for (final day in _payload().days) {
        expect(day.minutes.keys, unorderedEquals(kWidgetPrayers));
        expect(day.minutes.containsKey(Prayer.sunrise), isFalse);
        for (final prayer in kWidgetPrayers) {
          expect(day.clocks[prayer], isNotEmpty, reason: '$prayer');
        }
      }
    });

    test('the record survives JSON and stays small', () {
      final json = _payload().toJsonString();
      final decoded = jsonDecode(json) as Map<String, Object?>;
      expect(decoded['v'], 1);
      expect(decoded['city'], 'القاهرة');
      final days = decoded['days'] as List<Object?>;
      expect(days, hasLength(kWidgetPayloadDays));
      final first = days.first as Map<String, Object?>;
      expect(first['d'], '2026-12-30');
      expect((first['m'] as Map)['fajr'], 318);
      expect((first['c'] as Map)['fajr'], '٥:١٨ ص');
      expect(first['at'], isNotEmpty);
      // The native side keeps this in preferences and parses it on every
      // refresh: it has to stay a few kilobytes, not a few hundred.
      expect(json.length, lessThan(40000));
    });
  });

  group('آية اليوم', () {
    test('is decided by the date, so every device shows the same one', () {
      final a = ayahOfTheDay(DateTime(2026, 12, 30));
      final b = ayahOfTheDay(DateTime(2026, 12, 30, 23, 59));
      expect(a.text, b.text);
      expect(a.text, isNotEmpty);
    });

    test('moves on with the date and comes back round the list', () {
      final today = ayahOfTheDay(DateTime(2026, 12, 30));
      final tomorrow = ayahOfTheDay(DateTime(2026, 12, 31));
      expect(tomorrow.text, isNot(today.text));
      final sameSlotNextRound = ayahOfTheDay(
        DateTime(2026, 12, 30 + kDailyAyat.length),
      );
      expect(sameSlotNextRound.text, today.text);
    });

    test('every ayah in the list is a real one from the shipped mushaf', () {
      expect(kDailyAyat, hasLength(30));
      final refs = <String>{};
      for (final ayah in kDailyAyat) {
        expect(ayah.text.trim(), isNotEmpty);
        expect(ayah.suraNameAr.trim(), isNotEmpty);
        expect(ayah.sura, inInclusiveRange(1, 114));
        expect(ayah.aya, greaterThan(0));
        expect(refs.add('${ayah.sura}:${ayah.aya}'), isTrue);
      }
    });

    test('the reference follows the digit setting', () {
      final ayah = ayahOfTheDay(_now);
      const format = DisplayFormat(arabicDigits: true);
      const latin = DisplayFormat(arabicDigits: false);
      expect(ayah.reference(format.digits), contains('سورة'));
      expect(ayah.reference(latin.digits), matches(RegExp(r'[0-9]')));
    });
  });
}
