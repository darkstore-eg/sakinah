part of '../sakina_home_widget.dart';

/// The five prayers a widget row shows, in the order the sun moves.
///
/// Sunrise is left out on purpose: the app lists it, but it is not a prayer
/// and a widget has room for the five a person prays.
const kWidgetPrayers = <Prayer>[
  Prayer.fajr,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];

/// One ayah, and where in the mushaf it is.
final class DailyAyah {
  const DailyAyah({
    required this.sura,
    required this.aya,
    required this.suraNameAr,
    required this.text,
  });

  final int sura;
  final int aya;
  final String suraNameAr;

  /// Hafs text, verbatim from the mushaf the app ships.
  final String text;

  /// `سورة البقرة ١٥٢` — the reference, so the reader can open it.
  String reference(String Function(String) digits) =>
      'سورة $suraNameAr ${digits('$aya')}';
}

/// The ayah for [day]: fixed by the date itself, never by chance, so every
/// device shows the same ayah on the same day and it moves on when the date
/// does. Same rule as بوصلة الخير's deed of the day.
DailyAyah ayahOfTheDay(DateTime day) {
  final index = _daysSinceEpoch(day) % kDailyAyat.length;
  return kDailyAyat[index < 0 ? index + kDailyAyat.length : index];
}

/// Whole days between [day] and 1970-01-01 in UTC, which has no DST and no
/// leap-second surprises: the same calendar date always gives the same number.
int _daysSinceEpoch(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// One calendar day as the widget needs it: the times, how to print them, and
/// the day's ayah.
final class WidgetDay {
  const WidgetDay({
    required this.date,
    required this.hijriLabel,
    required this.minutes,
    required this.clocks,
    required this.ayahReference,
    required this.ayahText,
  });

  final DateTime date;
  final String hijriLabel;

  /// Minutes after local midnight, per prayer. The widget compares these to
  /// find the next prayer; the strings are only for showing.
  final Map<Prayer, int> minutes;

  /// The time already formatted the way the app formats it (12/24-hour and
  /// digit settings applied), so the widget cannot drift from the app.
  final Map<Prayer, String> clocks;

  /// `سورة البقرة ١٥٢`, digits already following the person's setting.
  final String ayahReference;

  /// The ayah itself, verbatim from the mushaf the app ships.
  final String ayahText;

  /// `2026-12-31`, the key the widget looks a day up by.
  String get isoDate =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

/// Everything the widget shows, as one record.
final class WidgetPayload {
  const WidgetPayload({
    required this.cityName,
    required this.cityId,
    required this.days,
    required this.generatedAt,
  });

  final String cityName;
  final String cityId;
  final List<WidgetDay> days;
  final DateTime generatedAt;

  /// The record the native side stores. Keys are short because this string is
  /// kept in the app's preferences and parsed on every widget refresh.
  String toJsonString() => jsonEncode({
    'v': 1,
    'at': generatedAt.millisecondsSinceEpoch,
    'city': cityName,
    'cityId': cityId,
    'days': [
      for (final day in days)
        {
          'd': day.isoDate,
          'h': day.hijriLabel,
          'm': {
            for (final prayer in kWidgetPrayers)
              prayer.name: day.minutes[prayer],
          },
          'c': {
            for (final prayer in kWidgetPrayers)
              prayer.name: day.clocks[prayer],
          },
          'ar': day.ayahReference,
          'at': day.ayahText,
        },
    ],
  });
}

/// Builds the record for [days] days starting on [now]'s date, from the
/// settings the person actually chose.
///
/// Returns null when this build cannot resolve the city's timezone: the widget
/// must then keep the times it already has rather than show another city's, the
/// same rule the app's home screen follows.
WidgetPayload? buildWidgetPayload({
  required AppSettings settings,
  required DateTime now,
  int days = kWidgetPayloadDays,
}) {
  final city = cityForSettings(settings);
  final format = DisplayFormat.fromSettings(settings);
  final config = prayerConfigForKey(settings.configKey)
      .copyWith(asrFactor: settings.madhab.asrFactor);
  final built = <WidgetDay>[];
  for (var offset = 0; offset < days; offset++) {
    final date = DateTime(now.year, now.month, now.day + offset);
    final inputs = tryPrayerInputsForCity(
      city: city,
      date: date,
      configKey: settings.configKey,
      asrFactor: settings.madhab.asrFactor,
    );
    if (inputs == null) return null;
    final day = calculatePrayerTimes(
      lat: city.lat,
      lng: city.lng,
      date: date,
      utcOffsetMinutes: inputs.utcOffsetMinutes,
      config: config,
    );
    built.add(
      WidgetDay(
        date: date,
        // The Hijri line is the app's own: the same call, with the same
        // adjustment setting, that the home screen makes. The widget shows
        // this string and never derives a date itself, so the two cannot
        // disagree about which day it is.
        hijriLabel: format.hijri(
          HijriDate.fromGregorian(
            date,
            adjustmentDays: settings.hijriAdjustmentDays,
          ),
        ),
        minutes: {for (final p in kWidgetPrayers) p: day.minutes[p]!},
        clocks: {
          for (final p in kWidgetPrayers) p: format.clock(day.minutes[p]!),
        },
        ayahReference: ayahOfTheDay(date).reference(format.digits),
        ayahText: ayahOfTheDay(date).text,
      ),
    );
  }
  return WidgetPayload(
    cityName: city.nameAr,
    cityId: city.id,
    days: built,
    generatedAt: now,
  );
}

/// How many days one record covers. Forty days is roughly six weeks of
/// widget refreshes with no app launch: long enough that a person who stops
/// opening the app still sees correct times, and small enough that the record
/// stays a few kilobytes.
const kWidgetPayloadDays = 40;
