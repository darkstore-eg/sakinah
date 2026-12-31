import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_fasting/sakina_fasting.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';

/// The first day in [from]..[to] whose Hijri date matches [test].
DateTime findHijri(DateTime from, DateTime to, bool Function(HijriDate) test) {
  var day = DateTime(from.year, from.month, from.day);
  while (!day.isAfter(to)) {
    final hijri = HijriDate.fromGregorian(day);
    if (test(hijri)) return day;
    day = day.add(const Duration(days: 1));
  }
  fail('no matching Hijri date in the window');
}

void main() {
  test('a Monday is a voluntary fast', () {
    final monday = DateTime(2026, 12, 28);
    expect(monday.weekday, DateTime.monday);
    final day = fastingDayFor(monday)!;
    expect(day.kinds, contains(FastingKind.monday));
    expect(day.rulingAr, 'سنة');
    expect(day.isFasting, isTrue);
  });

  test('a Thursday is a voluntary fast', () {
    final thursday = DateTime(2026, 12, 31);
    expect(thursday.weekday, DateTime.thursday);
    expect(
      fastingDayFor(thursday)!.kinds,
      contains(FastingKind.thursday),
    );
  });

  test('Ramadan is an obligation, not a voluntary fast', () {
    final ramadan = findHijri(
      DateTime(2026, 1, 1),
      DateTime(2026, 12, 31),
      (hijri) => hijri.month == 9 && hijri.day == 2,
    );
    final day = fastingDayFor(ramadan)!;
    expect(day.kinds, contains(FastingKind.ramadan));
    expect(day.rulingAr, 'فرض');
    expect(day.isFasting, isTrue);
  });

  test('the white days are the 13th, 14th and 15th', () {
    for (final wanted in <int>[13, 14, 15]) {
      final date = findHijri(
        DateTime(2026, 1, 1),
        DateTime(2026, 12, 31),
        (hijri) => hijri.day == wanted && hijri.month == 2,
      );
      final day = fastingDayFor(date)!;
      expect(day.hijri.day, wanted);
      expect(day.kinds, contains(FastingKind.whiteDay));
    }
  });

  test('Eid al-Fitr is never a fasting day', () {
    final eid = findHijri(
      DateTime(2026, 1, 1),
      DateTime(2026, 12, 31),
      (hijri) => hijri.month == 10 && hijri.day == 1,
    );
    final day = fastingDayFor(eid)!;
    expect(day.isForbidden, isTrue);
    expect(day.isFasting, isFalse);
    expect(day.kinds, isEmpty);
    expect(day.forbiddenReasonAr, contains('عيد الفطر'));
  });

  test('the day of the sacrifice and Tashreeq are never fasting days', () {
    for (final wanted in <int>[10, 11, 12, 13]) {
      final date = findHijri(
        DateTime(2026, 1, 1),
        DateTime(2026, 12, 31),
        (hijri) => hijri.month == 12 && hijri.day == wanted,
      );
      final day = fastingDayFor(date)!;
      expect(day.isForbidden, isTrue, reason: '12/$wanted');
      expect(day.isFasting, isFalse, reason: '12/$wanted');
    }
  });

  test('a date the Hijri table does not cover gives null, not a guess', () {
    expect(fastingDayFor(DateTime(1900, 1, 1)), isNull);
  });

  test('the coming days never include a forbidden day', () {
    final days = upcomingFastingDays(
      from: DateTime(2026, 12, 31),
      count: 12,
      searchDays: 200,
    );
    expect(days, isNotEmpty);
    for (final day in days) {
      expect(day.isFasting, isTrue);
      expect(day.isForbidden, isFalse);
    }
  });

  test('the Hijri correction moves the day with the settings', () {
    final date = DateTime(2026, 12, 31);
    final plain = fastingDayFor(date)!;
    final plus = fastingDayFor(date, hijriAdjustmentDays: 1)!;
    expect(plus.hijri.day, isNot(plain.hijri.day));
  });
}
