/// The reminder the night before a fast.
///
/// Pure: no plugin, no clock of its own. The caller passes `now` and the
/// Hijri correction, and gets back the occurrences to hand to the system.
/// That is what lets the whole rule be tested without a phone.
library;

import 'day.dart';
import 'preferences.dart';

/// One notification: when it fires, and what it says.
final class FastingReminder {
  const FastingReminder({
    required this.id,
    required this.when,
    required this.titleAr,
    required this.bodyAr,
  });

  /// Platform notification id. The range starts far from the adhan's ids
  /// (1000s) and the adhkar reminders' (5100/5200), so one feature's
  /// cancel can never take another's alert with it.
  final int id;

  /// Local wall-clock time the notification fires.
  final DateTime when;

  final String titleAr;
  final String bodyAr;

  @override
  String toString() => 'FastingReminder($id, $when, $titleAr)';
}

/// Builds the schedule: for each fasted day in the window, one reminder on
/// the evening before.
final class FastingReminderPlanner {
  const FastingReminderPlanner({
    this.daysAhead = 21,
    this.firstNotificationId = 6100,
  });

  /// How far ahead the schedule is built. Android loses alarms across a
  /// reboot and a phone can sit in a drawer for weeks, so the app rebuilds
  /// this on every launch; the window only has to outlast a few days.
  final int daysAhead;

  final int firstNotificationId;

  List<FastingReminder> plan({
    required DateTime now,
    required FastingPreferences preferences,
    int hijriAdjustmentDays = 0,
    bool arabicDigits = true,
  }) {
    if (!preferences.reminderEnabled) return const <FastingReminder>[];
    final out = <FastingReminder>[];
    var id = firstNotificationId;
    final today = DateTime(now.year, now.month, now.day);
    for (var i = 1; i <= daysAhead; i++) {
      final day = fastingDayFor(
        today.add(Duration(days: i)),
        hijriAdjustmentDays: hijriAdjustmentDays,
      );
      if (day == null || !day.isFasting) continue;
      final eve = today.add(Duration(days: i - 1));
      final when = DateTime(
        eve.year,
        eve.month,
        eve.day,
        preferences.reminderMinutes ~/ 60,
        preferences.reminderMinutes % 60,
      );
      // A reminder for an hour that already passed is not a reminder: it
      // would fire the moment the schedule is written.
      if (!when.isAfter(now)) continue;
      out.add(
        FastingReminder(
          id: id++,
          when: when,
          titleAr: 'بكرة ${weekdayAr(day.date)}',
          bodyAr: '${day.labelsAr} (${day.rulingAr}). '
              '${day.hijriLabel(arabicDigits: arabicDigits)} — النية قبل الفجر.',
        ),
      );
    }
    return out;
  }
}
