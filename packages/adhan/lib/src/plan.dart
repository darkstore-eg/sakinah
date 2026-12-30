/// Turns prayer times into the exact local moments a notification is due.
///
/// Pure: no plugin, no clock, no network. The caller supplies `now` and the
/// UTC offset that is actually in force on each date, which is what keeps
/// the schedule right across a daylight-saving change instead of an hour
/// off for half the year.
library;

import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

import 'preferences.dart';

/// UTC offset, in minutes, in force on [date] in [timezoneId].
typedef UtcOffsetResolver = int Function(DateTime date, String timezoneId);

/// One notification that should exist.
final class AdhanOccurrence {
  const AdhanOccurrence({
    required this.prayer,
    required this.when,
    required this.cityId,
    required this.timezoneId,
    required this.id,
  });

  final Prayer prayer;

  /// Local wall-clock time in the city's zone.
  final DateTime when;
  final String cityId;
  final String timezoneId;

  /// Stable platform notification id.
  final int id;

  /// `date+prayer+city`, the key the prayer package defines; scheduling the
  /// same key twice replaces rather than duplicates.
  String get key => '${when.year.toString().padLeft(4, '0')}-'
      '${when.month.toString().padLeft(2, '0')}-'
      '${when.day.toString().padLeft(2, '0')}+${prayer.name}+$cityId';

  @override
  String toString() => 'AdhanOccurrence($key, $when, id: $id)';
}

final class AdhanPlanner {
  const AdhanPlanner({this.daysAhead = 7, this.firstNotificationId = 4100});

  /// How far ahead to schedule. Seven days keeps the count well under the
  /// 64 pending notifications iOS allows (5 prayers x 7 = 35).
  final int daysAhead;

  /// First platform notification id; each (prayer, day) gets its own.
  final int firstNotificationId;

  List<AdhanOccurrence> plan({
    required City city,
    required String configKey,
    required DateTime now,
    required AdhanPreferences preferences,
    required UtcOffsetResolver offsetMinutesFor,
  }) {
    if (!preferences.anyEnabled) return const <AdhanOccurrence>[];
    final config = prayerConfigForKey(configKey);
    final today = DateTime(now.year, now.month, now.day);
    final occurrences = <AdhanOccurrence>[];
    for (var dayIndex = 0; dayIndex < daysAhead; dayIndex++) {
      final date = DateTime(today.year, today.month, today.day + dayIndex);
      final offset = offsetMinutesFor(date, city.timezoneId);
      final day = calculatePrayerTimes(
        lat: city.lat,
        lng: city.lng,
        date: date,
        utcOffsetMinutes: offset,
        config: config,
      );
      for (final prayer in adhanPrayers) {
        if (!preferences.isEnabled(prayer)) continue;
        final minutes = day.minutes[prayer];
        if (minutes == null) continue;
        final when = DateTime(
          date.year,
          date.month,
          date.day,
          minutes ~/ 60,
          minutes % 60,
        );
        if (!when.isAfter(now)) continue;
        occurrences.add(
          AdhanOccurrence(
            prayer: prayer,
            when: when,
            cityId: city.id,
            timezoneId: city.timezoneId,
            id: firstNotificationId + prayer.index * 100 + dayIndex,
          ),
        );
      }
    }
    return occurrences;
  }
}
