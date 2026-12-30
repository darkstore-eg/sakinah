/// What the phone should schedule for the adhan notifications.
///
/// This is the part that has to be right, and it is plain Dart: which
/// prayers notify, on which days, at which absolute instant, with which
/// title and body. The app turns each [AdhanAlertRequest] into one local
/// notification; nothing here touches a platform channel, so the plan is
/// testable without a phone.
///
/// Horizon: [kAdhanPlanDays] days. iOS caps an app at 64 pending
/// notifications, and five prayers over 14 days would exceed it, so the
/// app re-plans every time it is opened (and after a settings change).
/// Prayer times move a minute or two a day, so a daily-repeating
/// notification at a fixed clock time would drift and is not used.
library;

import 'package:sakina_prayer_logic/prayer_logic.dart';

import '../prayer_wiring.dart';

/// Days of alerts to schedule at once. 7 x 5 = 35 notifications, inside
/// the 64 iOS allows, and long enough that a user who opens the app once
/// a week still hears every adhan.
const kAdhanPlanDays = 7;

/// One adhan notification to schedule.
final class AdhanAlertRequest {
  const AdhanAlertRequest({
    required this.id,
    required this.prayer,
    required this.at,
    required this.titleAr,
    required this.bodyAr,
    required this.alert,
  });

  /// Stable per (prayer, day-offset): re-planning the same day replaces
  /// the same notification instead of stacking a duplicate.
  final int id;

  final Prayer prayer;

  /// Absolute instant, UTC. The city's UTC offset (DST included) is
  /// already applied, so a phone set to another zone still fires at the
  /// city's adhan.
  final DateTime at;

  final String titleAr;
  final String bodyAr;
  final AdhanAlert alert;

  @override
  String toString() =>
      'AdhanAlertRequest($id, ${prayer.name}, ${at.toIso8601String()}, '
      '${alert.name})';
}

/// The alerts to schedule for the next [days] days, from [from] on.
///
/// Empty when no prayer is switched on, and empty for a city whose
/// timezone this build cannot resolve (the same honest dead end the home
/// screen shows: no times, so no alerts either).
List<AdhanAlertRequest> buildAdhanPlan({
  required AppSettings settings,
  required City city,
  required DateTime from,
  int days = kAdhanPlanDays,
}) {
  if (settings.adhanPrayers.isEmpty || days <= 0) {
    return const <AdhanAlertRequest>[];
  }
  final plan = <AdhanAlertRequest>[];
  final startUtc = from.toUtc();
  for (var dayOffset = 0; dayOffset < days; dayOffset++) {
    final approx = startUtc.add(Duration(days: dayOffset));
    // Two passes: the offset decides the city's calendar day, and the
    // calendar day decides the offset on a DST changeover.
    var offset = _offsetOrNull(city, approx);
    if (offset == null) return const <AdhanAlertRequest>[];
    var cityDay = approx.add(Duration(minutes: offset));
    offset = _offsetOrNull(city, cityDay) ?? offset;
    cityDay = approx.add(Duration(minutes: offset));

    final date = DateTime.utc(cityDay.year, cityDay.month, cityDay.day);
    final inputs = tryPrayerInputsForCity(
      city: city,
      date: date,
      configKey: settings.configKey,
      asrFactor: settings.madhab.asrFactor,
    );
    if (inputs == null) return const <AdhanAlertRequest>[];
    final day = calculatePrayerTimes(
      lat: inputs.lat,
      lng: inputs.lng,
      date: inputs.date,
      utcOffsetMinutes: inputs.utcOffsetMinutes,
      config: prayerConfigForKey(inputs.configKey)
          .copyWith(asrFactor: inputs.asrFactor),
    );
    for (final prayer in kAdhanPrayers) {
      if (!settings.adhanPrayers.contains(prayer)) continue;
      final minutes = day.minutes[prayer];
      if (minutes == null) continue;
      final at = date
          .add(Duration(minutes: minutes))
          .subtract(Duration(minutes: offset));
      if (!at.isAfter(from)) continue;
      plan.add(
        AdhanAlertRequest(
          id: prayer.index * 100 + dayOffset,
          prayer: prayer,
          at: at,
          titleAr: 'حان وقت صلاة ${prayerNameAr(prayer)}',
          bodyAr:
              'مواقيت ${city.nameAr} · '
              '${formatPrayerClock(minutes, use24Hour: settings.use24Hour, arabicDigits: settings.arabicDigits)}',
          alert: settings.adhanAlert,
        ),
      );
    }
  }
  plan.sort((a, b) => a.at.compareTo(b.at));
  return plan;
}

int? _offsetOrNull(City city, DateTime date) {
  try {
    return utcOffsetMinutesForCity(city, date);
  } on UnsupportedError {
    return null;
  }
}
