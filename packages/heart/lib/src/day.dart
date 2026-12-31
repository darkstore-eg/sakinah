/// Local calendar days, as the heart section counts them.
///
/// Everything here reads the phone's own clock and calendar: a day is the
/// local date, and the deed rotation counts local dates. No time zone and
/// no location is written anywhere, because nothing leaves the device.
library;

/// The local calendar day of [at] as `yyyy-mm-dd`.
///
/// This is the key both records use. It sorts as text, which is what lets
/// the log list days newest-first without parsing anything.
String dayKey(DateTime at) {
  final month = at.month.toString().padLeft(2, '0');
  final day = at.day.toString().padLeft(2, '0');
  return '${at.year}-$month-$day';
}

/// Whole days from 1970-01-01 to the calendar date of [at].
///
/// The date only: the time of day never moves it, so today's suggestion
/// cannot change at noon, and a date gives the same number on every device
/// and in every time zone. That is what makes the deed rotation
/// deterministic rather than random.
int dayNumber(DateTime at) =>
    DateTime.utc(at.year, at.month, at.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// Parses a `yyyy-mm-dd` key back to that day at midnight local time.
///
/// Returns null for anything else, including a real-looking date that does
/// not exist (`2026-02-31`): a record with a broken key is dropped, never
/// guessed at.
DateTime? parseDayKey(String key) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key);
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime(year, month, day);
  // DateTime rolls 2026-02-31 into March; a date that moved is not a date.
  if (date.year != year || date.month != month || date.day != day) {
    return null;
  }
  return date;
}

const _weekdaysAr = <String>[
  'الاتنين',
  'التلات',
  'الأربع',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const _monthsAr = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

const _arabicDigits = <String>[
  '٠',
  '١',
  '٢',
  '٣',
  '٤',
  '٥',
  '٦',
  '٧',
  '٨',
  '٩'
];

String _number(int value, bool arabicDigits) {
  final latin = value.toString();
  if (!arabicDigits) return latin;
  return latin.split('').map((d) => _arabicDigits[int.parse(d)]).join();
}

/// A day as the section writes it: «الخميس ٣١ ديسمبر», and with the year
/// when the day is the one on screen.
String dayLabelAr(
  DateTime day, {
  bool arabicDigits = true,
  bool withYear = false,
}) {
  final weekday = _weekdaysAr[day.weekday - 1];
  final month = _monthsAr[day.month - 1];
  final number = _number(day.day, arabicDigits);
  if (!withYear) return '$weekday $number $month';
  return '$weekday $number $month ${_number(day.year, arabicDigits)}';
}
