/// Wiring layer between Sakina screens and `sakina_prayer_logic`.
///
/// Requirement (Pachat #961): recompute when the day, the timezone, or
/// the location changes; no network and no SAMPLE data anywhere.
///
/// The generic controller is calculator-agnostic, and this package also
/// ships the concrete composition used by the apps:
/// [createPrayerScheduleController] calls `calculatePrayerTimes` with the
/// [PrayerConfig] mapped from `configKey` ([prayerConfigForKey]), and
/// [prayerInputsForCity] resolves the UTC offset from `City.timezoneId`
/// ([utcOffsetMinutesForCity]: `egyptUtcOffsetMinutes` for
/// `Africa/Cairo`). Screens read [PrayerScheduleController.current] and
/// call [PrayerScheduleController.refresh] on resume / timer tick /
/// settings change; the controller recomputes only when an input that
/// can change the result actually changed.
library;

import 'package:sakina_prayer_logic/prayer_logic.dart';

export 'src/adhan_plan.dart';
export 'src/settings.dart';

/// Everything that can change a computed prayer day. Two inputs with
/// the same [cacheKey] must produce the same schedule.
final class PrayerInputs {
  const PrayerInputs({
    required this.date,
    required this.timezoneId,
    required this.utcOffsetMinutes,
    required this.lat,
    required this.lng,
    required this.cityId,
    this.configKey = 'egyptian_general_authority_of_survey',
    this.asrFactor = 1,
  });

  /// Calendar day only (time-of-day is ignored by [cacheKey]).
  final DateTime date;
  final String timezoneId;

  /// Actual offset in force on [date], DST included. For
  /// `Africa/Cairo` resolve via `egyptUtcOffsetMinutes(date)` from
  /// sakina_prayer_logic; never pass a fixed offset.
  final int utcOffsetMinutes;
  final double lat;
  final double lng;
  final String cityId;

  /// Identifies method/tune settings; bump when settings change.
  final String configKey;

  /// Shadow multiplier for Asr: 1 is the majority rule, 2 is Hanafi.
  /// It is part of the cache key, so switching madhab recomputes
  /// instead of showing the previous method's Asr.
  final int asrFactor;

  String get cacheKey =>
      '${date.year}-${date.month}-${date.day}|$timezoneId|'
      '$utcOffsetMinutes|$lat|$lng|$cityId|$configKey|$asrFactor';

  @override
  bool operator ==(Object other) =>
      other is PrayerInputs && other.cacheKey == cacheKey;

  @override
  int get hashCode => cacheKey.hashCode;
}

typedef PrayerCalculator<T> = T Function(PrayerInputs inputs);

/// Holds the current schedule and recomputes exactly when inputs change.
final class PrayerScheduleController<T> {
  PrayerScheduleController({required PrayerCalculator<T> calculate})
    : _calculate = calculate;

  final PrayerCalculator<T> _calculate;
  PrayerInputs? _inputs;
  T? _current;
  int _computeCount = 0;

  T? get current => _current;
  PrayerInputs? get inputs => _inputs;

  /// Exposed for tests/diagnostics: how many real computations ran.
  int get computeCount => _computeCount;

  /// Returns the schedule for [inputs], recomputing only if the day,
  /// timezone, offset, location, city, or config changed since the
  /// last call. Call on: app resume, midnight timer, timezone change,
  /// location/city change, and prayer-settings change.
  T refresh(PrayerInputs inputs) {
    if (_current != null && _inputs == inputs) return _current as T;
    _inputs = inputs;
    _current = _calculate(inputs);
    _computeCount++;
    return _current as T;
  }

  /// Force recomputation on next [refresh] (e.g. after data-pack update).
  void invalidate() {
    _inputs = null;
    _current = null;
  }
}

/// `configKey` -> [PrayerConfig] for every calculation method
/// `sakina_prayer_logic` ships. Keys are the configs' `methodId`s, plus
/// `umm_al_qura_ramadan` for the Ramadan Isha variant. Changing the
/// `configKey` in [PrayerInputs] therefore changes the computed times,
/// not only the cache key.
final Map<String, PrayerConfig> prayerConfigsByKey = {
  PrayerConfig.egyptian.methodId: PrayerConfig.egyptian,
  PrayerConfig.muslimWorldLeague.methodId: PrayerConfig.muslimWorldLeague,
  PrayerConfig.karachi.methodId: PrayerConfig.karachi,
  'umm_al_qura': PrayerConfig.ummAlQura(),
  'umm_al_qura_ramadan': PrayerConfig.ummAlQura(isRamadan: true),
};

/// The [PrayerConfig] for [configKey]. Unknown keys throw instead of
/// silently falling back to a default method.
PrayerConfig prayerConfigForKey(String configKey) {
  final config = prayerConfigsByKey[configKey];
  if (config == null) {
    throw ArgumentError.value(
      configKey,
      'configKey',
      'unknown prayer calculation method; '
          'known keys: ${prayerConfigsByKey.keys.join(', ')}',
    );
  }
  return config;
}

/// UTC offset in force for [city] on [date], selected by
/// `city.timezoneId`.
///
/// `Africa/Cairo` is resolved locally by [egyptUtcOffsetMinutes]
/// (UTC+2 winter, UTC+3 summer). This tree contains no tz-database
/// mechanism for any other zone (no tz package, and `City` carries only
/// the `timezoneId` string), so for other zones the caller must resolve
/// the offset for that date, DST included, from platform tz data and
/// pass it as [callerResolvedOffsetMinutes]; without it this throws
/// [UnsupportedError] rather than guessing a fixed offset.
int utcOffsetMinutesForCity(
  City city,
  DateTime date, {
  int? callerResolvedOffsetMinutes,
}) {
  if (city.timezoneId == 'Africa/Cairo') {
    return egyptUtcOffsetMinutes(date);
  }
  if (callerResolvedOffsetMinutes != null) {
    return callerResolvedOffsetMinutes;
  }
  throw UnsupportedError(
    'No tz-database mechanism in this tree resolves "${city.timezoneId}"; '
    'resolve the offset for $date (DST included) from platform tz data '
    'and pass callerResolvedOffsetMinutes.',
  );
}

/// [PrayerInputs] for [city] on [date], with the offset resolved from
/// `city.timezoneId` via [utcOffsetMinutesForCity].
PrayerInputs prayerInputsForCity({
  required City city,
  required DateTime date,
  String configKey = 'egyptian_general_authority_of_survey',
  int asrFactor = 1,
  int? callerResolvedOffsetMinutes,
}) => PrayerInputs(
  date: date,
  timezoneId: city.timezoneId,
  utcOffsetMinutes: utcOffsetMinutesForCity(
    city,
    date,
    callerResolvedOffsetMinutes: callerResolvedOffsetMinutes,
  ),
  lat: city.lat,
  lng: city.lng,
  cityId: city.id,
  configKey: configKey,
  asrFactor: asrFactor,
);

/// The concrete controller the apps use: every recomputation calls
/// [calculatePrayerTimes] with `config:` set from the inputs'
/// `configKey` via [prayerConfigForKey].
PrayerScheduleController<PrayerDay> createPrayerScheduleController() =>
    PrayerScheduleController<PrayerDay>(
      calculate: (i) => calculatePrayerTimes(
        lat: i.lat,
        lng: i.lng,
        date: i.date,
        utcOffsetMinutes: i.utcOffsetMinutes,
        config: prayerConfigForKey(i.configKey)
            .copyWith(asrFactor: i.asrFactor),
      ),
    );

/// Arabic display name for a [Prayer], for the home screen rows.
String prayerNameAr(Prayer prayer) => switch (prayer) {
  Prayer.fajr => 'الفجر',
  Prayer.sunrise => 'الشروق',
  Prayer.dhuhr => 'الظهر',
  Prayer.asr => 'العصر',
  Prayer.maghrib => 'المغرب',
  Prayer.isha => 'العشاء',
};

/// Like [prayerInputsForCity], but returns null instead of throwing when
/// this tree cannot resolve the city's zone.
///
/// Callers must render an honest "timezone not supported yet" state on
/// null. Nothing is guessed and no fixed offset is invented, and the
/// failure never escapes into a `build` method.
PrayerInputs? tryPrayerInputsForCity({
  required City city,
  required DateTime date,
  String configKey = 'egyptian_general_authority_of_survey',
  int asrFactor = 1,
  int? callerResolvedOffsetMinutes,
}) {
  try {
    return prayerInputsForCity(
      city: city,
      date: date,
      configKey: configKey,
      asrFactor: asrFactor,
      callerResolvedOffsetMinutes: callerResolvedOffsetMinutes,
    );
  } on UnsupportedError {
    return null;
  }
}
