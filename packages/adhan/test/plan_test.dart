import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_adhan/sakina_adhan.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

const cairo = City(
  id: 'cairo',
  nameAr: 'القاهرة',
  nameEn: 'Cairo',
  governorateAr: 'القاهرة',
  lat: 30.0444,
  lng: 31.2357,
  timezoneId: 'Africa/Cairo',
  source: 'test',
  reviewed: true,
);

const allPrayers = AdhanPreferences(
  enabled: {
    Prayer.fajr: true,
    Prayer.dhuhr: true,
    Prayer.asr: true,
    Prayer.maghrib: true,
    Prayer.isha: true,
  },
);

void main() {
  final now = DateTime(2026, 7, 1, 10);

  List<AdhanOccurrence> plan({
    AdhanPreferences preferences = allPrayers,
    DateTime? at,
    int offset = 180,
    City city = cairo,
  }) =>
      const AdhanPlanner().plan(
        city: city,
        configKey: 'egyptian_general_authority_of_survey',
        now: at ?? now,
        preferences: preferences,
        offsetMinutesFor: (date, timezoneId) => offset,
      );

  test('plans a week of prayers, sunrise excluded', () {
    final occurrences = plan();
    expect(occurrences, hasLength(34));
    expect(occurrences.any((o) => o.prayer == Prayer.sunrise), isFalse);
    final firstDay =
        occurrences.where((o) => o.when.day == 1).map((o) => o.prayer).toList();
    expect(firstDay, [Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha]);
  });

  test('never schedules a moment that has already passed', () {
    final occurrences = plan();
    for (final occurrence in occurrences) {
      expect(occurrence.when.isAfter(now), isTrue, reason: '$occurrence');
    }
  });

  test('times come from the prayer calculation, not from a table', () {
    final occurrences = plan(
        preferences: const AdhanPreferences().withPrayer(
      Prayer.fajr,
      true,
    ));
    final first = occurrences.first;
    final day = calculatePrayerTimes(
      lat: cairo.lat,
      lng: cairo.lng,
      date: DateTime(2026, 7, 2),
      utcOffsetMinutes: 180,
      config: prayerConfigForKey('egyptian_general_authority_of_survey'),
    );
    final minutes = day.minutes[Prayer.fajr]!;
    expect(first.when, DateTime(2026, 7, 2, minutes ~/ 60, minutes % 60));
  });

  test('a different UTC offset moves the planned moment', () {
    final winter = plan(
      at: DateTime(2026, 1, 10, 0),
      offset: 120,
      preferences: const AdhanPreferences().withPrayer(Prayer.fajr, true),
    ).first;
    final summer = plan(
      at: DateTime(2026, 1, 10, 0),
      offset: 180,
      preferences: const AdhanPreferences().withPrayer(Prayer.fajr, true),
    ).first;
    expect(
      winter.when.difference(summer.when).inMinutes.abs(),
      greaterThan(30),
    );
  });

  test('the offset is resolved for each date, so a DST change is picked up',
      () {
    // Egypt: +2 until the last Thursday of April 2026, +3 after it.
    int offsetFor(DateTime date, String timezoneId) =>
        date.month == 4 && date.day > 24 ? 180 : 120;
    final occurrences = const AdhanPlanner().plan(
      city: cairo,
      configKey: 'egyptian_general_authority_of_survey',
      now: DateTime(2026, 4, 22, 0),
      preferences: const AdhanPreferences().withPrayer(Prayer.fajr, true),
      offsetMinutesFor: offsetFor,
    );
    final before = occurrences.firstWhere((o) => o.when.day == 23);
    final after = occurrences.firstWhere((o) => o.when.day == 28);
    expect(before.when.day, 23);
    expect(after.when.day, 28);
    // The transition moves the clock, so the same prayer lands an hour
    // earlier on the wall clock than a fixed +2 would have put it.
    final fixed = const AdhanPlanner()
        .plan(
          city: cairo,
          configKey: 'egyptian_general_authority_of_survey',
          now: DateTime(2026, 4, 22, 0),
          preferences: const AdhanPreferences().withPrayer(Prayer.fajr, true),
          offsetMinutesFor: (date, timezoneId) => 120,
        )
        .firstWhere((o) => o.when.day == 28);
    expect(after.when.difference(fixed.when).inMinutes.abs(), greaterThan(30));
  });

  test('nothing is planned when no prayer is switched on', () {
    expect(plan(preferences: const AdhanPreferences()), isEmpty);
  });

  test('ids are unique and stable for the same inputs', () {
    final first = plan().map((o) => o.id).toList();
    expect(first.toSet(), hasLength(first.length));
    expect(plan().map((o) => o.id).toList(), first);
  });

  test('the notification key carries the city and the date', () {
    final occurrence = plan().first;
    expect(occurrence.key, contains('cairo'));
    expect(occurrence.key, contains('2026-07-01'));
  });
}
