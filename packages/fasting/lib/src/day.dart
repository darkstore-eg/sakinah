/// The fasting calendar: what a day is, and which of the coming days are
/// fasted.
///
/// The Hijri date is the app's own (`HijriDate`: Umm al-Qura with the user's
/// ±1 day correction), so this section and the home screen's date line can
/// never disagree. Nothing here reaches the network.
library;

import 'package:sakina_prayer_logic/prayer_logic.dart';

/// Why a day is fasted. One day can carry more than one: a Monday inside
/// Ramadan is both.
enum FastingKind {
  ramadan('صيام رمضان', 'فرض'),
  monday('صيام الاثنين', 'سنة'),
  thursday('صيام الخميس', 'سنة'),
  whiteDay('الأيام البيض', 'سنة');

  const FastingKind(this.labelAr, this.rulingAr);

  final String labelAr;

  /// How the day is ruled: the fast of Ramadan is an obligation, the rest
  /// are voluntary. The screen says which, and never mixes the two.
  final String rulingAr;
}

const List<String> _weekdaysAr = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

/// The Arabic weekday name of [date]. Monday first, like [DateTime.weekday].
String weekdayAr(DateTime date) => _weekdaysAr[date.weekday - 1];

/// One Gregorian day with its Hijri date and what is fasted in it.
final class FastingDay {
  const FastingDay({
    required this.date,
    required this.hijri,
    required this.kinds,
    this.forbiddenReasonAr,
  });

  final DateTime date;
  final HijriDate hijri;

  /// Empty on a day that is neither an obligation nor a voluntary fast.
  final List<FastingKind> kinds;

  /// Set on the days the Law forbids fasting: Eid al-Fitr and the days of
  /// Eid al-Adha and Tashreeq. A day can be a Monday and still not be
  /// fasted, and the screen must not call it a Monday fast.
  final String? forbiddenReasonAr;

  bool get isForbidden => forbiddenReasonAr != null;

  /// True when this day is fasted and the fast is not forbidden.
  bool get isFasting => kinds.isNotEmpty && !isForbidden;

  /// "صيام الاثنين و الأيام البيض", or an empty string on a plain day.
  String get labelsAr => kinds.map((kind) => kind.labelAr).join(' و ');

  /// The ruling of the strongest fast in the day: Ramadan outranks the
  /// voluntary ones, because a voluntary fast inside Ramadan is not a
  /// separate thing.
  String get rulingAr => kinds.contains(FastingKind.ramadan) ? 'فرض' : 'سنة';

  /// The Hijri date as one line, digits following [arabicDigits].
  String hijriLabel({bool arabicDigits = true}) =>
      formatHijriLabel(hijri, arabicDigits: arabicDigits);

  /// "الاثنين ١٣ رجب ١٤٤٧ هـ" — the line the list and the notification use.
  String dayLabel({bool arabicDigits = true}) =>
      '${weekdayAr(date)} ${hijriLabel(arabicDigits: arabicDigits)}';

  @override
  String toString() => 'FastingDay($date, ${kinds.join(',')})';
}

/// The day [date] falls on, or null when the Hijri table does not cover it.
///
/// The table covers 1440-1470 AH. Outside it the app says so instead of
/// guessing a date, which is why this returns null rather than throwing.
FastingDay? fastingDayFor(DateTime date, {int hijriAdjustmentDays = 0}) {
  final day = DateTime(date.year, date.month, date.day);
  final HijriDate hijri;
  try {
    hijri = HijriDate.fromGregorian(
      day,
      adjustmentDays: hijriAdjustmentDays,
    );
  } on Object {
    return null;
  }

  // The two Eids and the days of Tashreeq: fasting is forbidden in them,
  // and a screen that called them a voluntary fast would be teaching a
  // wrong act. 1 Shawwal is Eid al-Fitr; 10-13 Dhul-Hijjah are the day of
  // the sacrifice and the three days after it.
  if (hijri.month == 10 && hijri.day == 1) {
    return FastingDay(
      date: day,
      hijri: hijri,
      kinds: const <FastingKind>[],
      forbiddenReasonAr: 'أول شوال، عيد الفطر — الصيام فيه محرّم.',
    );
  }
  if (hijri.month == 12 && hijri.day >= 10 && hijri.day <= 13) {
    return FastingDay(
      date: day,
      hijri: hijri,
      kinds: const <FastingKind>[],
      forbiddenReasonAr: hijri.day == 10
          ? 'يوم النحر، عيد الأضحى — الصيام فيه محرّم.'
          : 'من أيام التشريق (١١–١٣ ذو الحجة) — الصيام فيها محرّم.',
    );
  }

  final kinds = <FastingKind>[];
  if (hijri.month == 9) kinds.add(FastingKind.ramadan);
  if (day.weekday == DateTime.monday) kinds.add(FastingKind.monday);
  if (day.weekday == DateTime.thursday) kinds.add(FastingKind.thursday);
  // The white days: the 13th, 14th and 15th of every Hijri month.
  if (hijri.day == 13 || hijri.day == 14 || hijri.day == 15) {
    kinds.add(FastingKind.whiteDay);
  }

  return FastingDay(date: day, hijri: hijri, kinds: kinds);
}

/// The next [count] fasted days after [from], looking at most [searchDays]
/// days ahead. A day the Law forbids is skipped, not listed.
List<FastingDay> upcomingFastingDays({
  required DateTime from,
  int count = 8,
  int searchDays = 90,
  int hijriAdjustmentDays = 0,
}) {
  final start = DateTime(from.year, from.month, from.day);
  final out = <FastingDay>[];
  for (var i = 1; i <= searchDays && out.length < count; i++) {
    final day = fastingDayFor(
      start.add(Duration(days: i)),
      hijriAdjustmentDays: hijriAdjustmentDays,
    );
    if (day != null && day.isFasting) out.add(day);
  }
  return out;
}
