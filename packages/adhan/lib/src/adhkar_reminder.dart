/// The two adhkar reminders: morning after Fajr, evening after Asr.
///
/// Pure: no plugin, no clock, no network. The caller supplies `now` and the
/// UTC offset in force on each date, exactly like the adhan planner, so the
/// reminders follow the prayer times across a daylight-saving change.
library;

import 'dart:convert';

import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

import 'plan.dart' show UtcOffsetResolver;
import 'preferences.dart' show prayerLabelAr;
import 'store.dart';

/// Which of the two reminders this is.
///
/// Each one follows the prayer it belongs to by default: a person who reads
/// the morning adhkar reads them after Fajr, not at a clock time that
/// drifts through the year.
enum AdhkarReminderKind {
  morning(
    id: 'morning',
    labelAr: 'أذكار الصباح',
    prayer: Prayer.fajr,
    firstNotificationId: 5100,
  ),
  evening(
    id: 'evening',
    labelAr: 'أذكار المساء',
    prayer: Prayer.asr,
    firstNotificationId: 5200,
  );

  const AdhkarReminderKind({
    required this.id,
    required this.labelAr,
    required this.prayer,
    required this.firstNotificationId,
  });

  final String id;
  final String labelAr;

  /// The prayer the default time is measured from.
  final Prayer prayer;

  /// First platform notification id for this reminder; each scheduled day
  /// gets its own from here.
  final int firstNotificationId;

  /// How long after the prayer the default reminder falls.
  static const int defaultOffsetMinutes = 60;

  static AdhkarReminderKind fromId(Object? raw) => values.firstWhere(
        (kind) => kind.id == raw,
        orElse: () => AdhkarReminderKind.morning,
      );

  /// What the settings row says about the default: "بعد الفجر بساعة".
  String get defaultLabelAr => 'بعد ${prayerLabelAr(prayer)} بساعة';
}

/// One reminder's setting: on or off, and the time it fires.
///
/// [customMinutes] is minutes from midnight. Null means "follow the prayer
/// plus [AdhkarReminderKind.defaultOffsetMinutes]", which is the default and
/// the only choice that stays right when the prayer moves.
final class AdhkarReminderSetting {
  const AdhkarReminderSetting({this.enabled = false, this.customMinutes});

  final bool enabled;
  final int? customMinutes;

  AdhkarReminderSetting withEnabled(bool on) =>
      AdhkarReminderSetting(enabled: on, customMinutes: customMinutes);

  /// Null goes back to following the prayer.
  AdhkarReminderSetting withTime(int? minutes) =>
      AdhkarReminderSetting(enabled: enabled, customMinutes: minutes);

  Map<String, Object?> toJson() => {
        'enabled': enabled,
        'minutes': customMinutes,
      };

  factory AdhkarReminderSetting.fromJson(Map<String, Object?> json) {
    final minutes = json['minutes'];
    final enabled = json['enabled'];
    return AdhkarReminderSetting(
      enabled: enabled is bool && enabled,
      // A value outside a day is not a time: fall back to the prayer.
      customMinutes:
          minutes is int && minutes >= 0 && minutes < 24 * 60 ? minutes : null,
    );
  }
}

/// Both reminders.
final class AdhkarReminderPreferences {
  const AdhkarReminderPreferences({
    this.morning = const AdhkarReminderSetting(),
    this.evening = const AdhkarReminderSetting(),
  });

  final AdhkarReminderSetting morning;
  final AdhkarReminderSetting evening;

  AdhkarReminderSetting forKind(AdhkarReminderKind kind) => switch (kind) {
        AdhkarReminderKind.morning => morning,
        AdhkarReminderKind.evening => evening,
      };

  AdhkarReminderPreferences withSetting(
    AdhkarReminderKind kind,
    AdhkarReminderSetting setting,
  ) =>
      switch (kind) {
        AdhkarReminderKind.morning => AdhkarReminderPreferences(
            morning: setting,
            evening: evening,
          ),
        AdhkarReminderKind.evening => AdhkarReminderPreferences(
            morning: morning,
            evening: setting,
          ),
      };

  bool get anyEnabled => morning.enabled || evening.enabled;

  /// Changes exactly when the scheduled set of reminders must change.
  String get signature => [
        for (final kind in AdhkarReminderKind.values)
          '${kind.id}:${forKind(kind).enabled}:${forKind(kind).customMinutes ?? 'prayer'}',
      ].join(',');

  Map<String, Object?> toJson() => {
        for (final kind in AdhkarReminderKind.values)
          kind.id: forKind(kind).toJson(),
      };

  factory AdhkarReminderPreferences.fromJson(Map<String, Object?> json) {
    AdhkarReminderSetting read(AdhkarReminderKind kind) {
      final raw = json[kind.id];
      return raw is Map
          ? AdhkarReminderSetting.fromJson(raw.cast<String, Object?>())
          : const AdhkarReminderSetting();
    }

    return AdhkarReminderPreferences(
      morning: read(AdhkarReminderKind.morning),
      evening: read(AdhkarReminderKind.evening),
    );
  }
}

/// Persists the two settings. One JSON string, like the adhan switches.
final class AdhkarReminderStore {
  AdhkarReminderStore({
    required this.store,
    this.key = 'sakina.adhkar.reminders.v1',
  });

  final KeyValueStore store;
  final String key;

  Future<AdhkarReminderPreferences> load() async {
    final raw = await store.read(key);
    if (raw == null || raw.isEmpty) return const AdhkarReminderPreferences();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const AdhkarReminderPreferences();
      return AdhkarReminderPreferences.fromJson(
        decoded.cast<String, Object?>(),
      );
    } on FormatException {
      return const AdhkarReminderPreferences();
    }
  }

  Future<void> save(AdhkarReminderPreferences preferences) =>
      store.write(key, jsonEncode(preferences.toJson()));
}

/// One reminder that should exist.
final class AdhkarReminderOccurrence {
  const AdhkarReminderOccurrence({
    required this.kind,
    required this.when,
    required this.timezoneId,
    required this.id,
  });

  final AdhkarReminderKind kind;

  /// Local wall-clock time in the city's zone.
  final DateTime when;
  final String timezoneId;

  /// Stable platform notification id.
  final int id;

  /// The payload the notification carries, so a tap knows where to go.
  /// One scheme for both reminders: `adhkar:morning` / `adhkar:evening`.
  String get payload => 'adhkar:${kind.id}';

  /// The kind a payload names, or null for anything else (an adhan alert,
  /// the test notification).
  static AdhkarReminderKind? kindFromPayload(String? payload) {
    if (payload == null || !payload.startsWith('adhkar:')) return null;
    final id = payload.substring('adhkar:'.length);
    for (final kind in AdhkarReminderKind.values) {
      if (kind.id == id) return kind;
    }
    return null;
  }

  @override
  String toString() => 'AdhkarReminderOccurrence(${kind.id}, $when, id: $id)';
}

/// Turns the two settings into the exact moments a reminder is due.
final class AdhkarReminderPlanner {
  const AdhkarReminderPlanner({
    this.daysAhead = 7,
    this.defaultOffsetMinutes = AdhkarReminderKind.defaultOffsetMinutes,
  });

  /// How far ahead to schedule. Seven days keeps the count well under the
  /// 64 pending notifications iOS allows (2 x 7 = 14).
  final int daysAhead;

  /// How long after the prayer the default reminder falls.
  final int defaultOffsetMinutes;

  /// The minutes-from-midnight a reminder fires at on [day].
  ///
  /// A custom time wins; otherwise it is the prayer plus the offset. Null
  /// when the prayer has no time that day (a latitude where it does not
  /// occur), and then nothing is scheduled instead of a guessed time.
  int? minutesFor({
    required AdhkarReminderKind kind,
    required AdhkarReminderSetting setting,
    required PrayerDay day,
  }) {
    final custom = setting.customMinutes;
    if (custom != null) return custom;
    final prayerMinutes = day.minutes[kind.prayer];
    if (prayerMinutes == null) return null;
    final minutes = prayerMinutes + defaultOffsetMinutes;
    // A reminder that would land past midnight belongs to the next day, and
    // a time this planner cannot express is not scheduled at all.
    return minutes < 24 * 60 ? minutes : null;
  }

  List<AdhkarReminderOccurrence> plan({
    required City city,
    required String configKey,
    required DateTime now,
    required AdhkarReminderPreferences preferences,
    required UtcOffsetResolver offsetMinutesFor,
  }) {
    if (!preferences.anyEnabled) return const <AdhkarReminderOccurrence>[];
    final config = prayerConfigForKey(configKey);
    final today = DateTime(now.year, now.month, now.day);
    final occurrences = <AdhkarReminderOccurrence>[];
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
      for (final kind in AdhkarReminderKind.values) {
        final setting = preferences.forKind(kind);
        if (!setting.enabled) continue;
        final minutes = minutesFor(kind: kind, setting: setting, day: day);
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
          AdhkarReminderOccurrence(
            kind: kind,
            when: when,
            timezoneId: city.timezoneId,
            id: kind.firstNotificationId + dayIndex,
          ),
        );
      }
    }
    return occurrences;
  }
}
