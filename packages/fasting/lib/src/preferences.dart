/// The section's own settings: the reminder switch, the hour it fires, and
/// the person's own mark on a day.
///
/// All of it is one small record on the device. Nothing here is sent
/// anywhere, and a mark is a note to oneself, not a record anyone reads.
library;

import 'dart:convert';

/// What the person wrote about their own day.
enum FastingMark {
  none('مش صايم'),
  voluntary('صيام تطوّع'),
  makeup('صيام قضاء');

  const FastingMark(this.labelAr);

  final String labelAr;

  static FastingMark fromId(Object? raw) => values.firstWhere(
        (mark) => mark.name == raw,
        orElse: () => FastingMark.none,
      );
}

/// The hour the reminder fires the night before, in minutes from midnight.
const int kDefaultFastingReminderMinutes = 21 * 60;

/// The hours the screen offers. Three choices, not a picker: a reminder
/// that lands at 3 a.m. is not a reminder.
const List<int> kFastingReminderChoices = <int>[20 * 60, 21 * 60, 22 * 60];

/// "٩ م" for 21:00, "٨ م" for 20:00.
String fastingReminderHourLabel(int minutes, {bool arabicDigits = true}) {
  final hour = minutes ~/ 60;
  final suffix = hour >= 12 ? 'م' : 'ص';
  final twelve = hour % 12 == 0 ? 12 : hour % 12;
  final text = '$twelve $suffix';
  return arabicDigits ? toArabicIndic(text) : text;
}

/// Arabic-Indic digits, local to the package so it does not depend on the
/// prayer package for one helper.
String toArabicIndic(String text) {
  const latin = '0123456789';
  const indic = '٠١٢٣٤٥٦٧٨٩';
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final index = latin.indexOf(char);
    buffer.write(index == -1 ? char : indic[index]);
  }
  return buffer.toString();
}

/// The whole record: the reminder, and the marks the person left.
final class FastingPreferences {
  const FastingPreferences({
    this.reminderEnabled = false,
    this.reminderMinutes = kDefaultFastingReminderMinutes,
    this.marks = const <String, FastingMark>{},
  });

  final bool reminderEnabled;

  /// Minutes from midnight on the eve of a fasting day.
  final int reminderMinutes;

  /// `yyyy-mm-dd` → the person's own mark for that day.
  final Map<String, FastingMark> marks;

  /// The key a date is stored under.
  static String keyFor(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  FastingMark markFor(DateTime date) => marks[keyFor(date)] ?? FastingMark.none;

  FastingPreferences withReminder(bool on) => FastingPreferences(
        reminderEnabled: on,
        reminderMinutes: reminderMinutes,
        marks: marks,
      );

  FastingPreferences withReminderMinutes(int minutes) => FastingPreferences(
        reminderEnabled: reminderEnabled,
        reminderMinutes: minutes,
        marks: marks,
      );

  /// Sets today's mark. [FastingMark.none] removes the entry instead of
  /// storing an empty one, so the record only holds days the person wrote
  /// something about.
  FastingPreferences withMark(DateTime date, FastingMark mark) {
    final next = Map<String, FastingMark>.of(marks);
    final key = keyFor(date);
    if (mark == FastingMark.none) {
      next.remove(key);
    } else {
      next[key] = mark;
    }
    return FastingPreferences(
      reminderEnabled: reminderEnabled,
      reminderMinutes: reminderMinutes,
      marks: _trim(next),
    );
  }

  /// Keeps the record small: the last 120 days, newest first. A mark from
  /// two years ago is not a log anyone reads, and the box it lives in is
  /// not the place to keep one.
  static Map<String, FastingMark> _trim(Map<String, FastingMark> marks) {
    if (marks.length <= 120)
      return Map<String, FastingMark>.unmodifiable(marks);
    final keys = marks.keys.toList()..sort();
    final kept = keys.sublist(keys.length - 120);
    return Map<String, FastingMark>.unmodifiable(
      <String, FastingMark>{for (final key in kept) key: marks[key]!},
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'reminderEnabled': reminderEnabled,
        'reminderMinutes': reminderMinutes,
        'marks': <String, String>{
          for (final entry in marks.entries) entry.key: entry.value.name,
        },
      };

  factory FastingPreferences.fromJson(Map<String, Object?> json) {
    final minutes = json['reminderMinutes'];
    final rawMarks = json['marks'];
    final marks = <String, FastingMark>{};
    if (rawMarks is Map) {
      for (final entry in rawMarks.entries) {
        final key = entry.key;
        if (key is! String) continue;
        final mark = FastingMark.fromId(entry.value);
        if (mark != FastingMark.none) marks[key] = mark;
      }
    }
    return FastingPreferences(
      reminderEnabled: json['reminderEnabled'] == true,
      reminderMinutes: minutes is int
          ? minutes.clamp(0, 23 * 60 + 59)
          : kDefaultFastingReminderMinutes,
      marks: Map<String, FastingMark>.unmodifiable(marks),
    );
  }

  /// The stored form. A record that cannot be read back is not a record,
  /// so this is the only encoder.
  String encode() => jsonEncode(toJson());

  /// Reads a stored record. A corrupt one gives the defaults instead of an
  /// exception on a screen the person just opened.
  factory FastingPreferences.decode(String? raw) {
    if (raw == null || raw.isEmpty) return const FastingPreferences();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        return FastingPreferences.fromJson(decoded);
      }
      if (decoded is Map) {
        return FastingPreferences.fromJson(
          decoded.map((key, value) => MapEntry('$key', value)),
        );
      }
    } on FormatException {
      return const FastingPreferences();
    }
    return const FastingPreferences();
  }

  @override
  bool operator ==(Object other) =>
      other is FastingPreferences &&
      other.reminderEnabled == reminderEnabled &&
      other.reminderMinutes == reminderMinutes &&
      _sameMarks(other.marks, marks);

  static bool _sameMarks(
      Map<String, FastingMark> a, Map<String, FastingMark> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        reminderEnabled,
        reminderMinutes,
        Object.hashAllUnordered(
          marks.entries.map((entry) => '${entry.key}:${entry.value.name}'),
        ),
      );
}
