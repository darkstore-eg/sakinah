# Sakina prayer screen wiring

## What is wired

`packages/prayer_wiring` (merged into the tree) holds
`PrayerScheduleController<T>` + `PrayerInputs`: it recomputes only when
day, timezoneId, utcOffsetMinutes (DST), lat/lng, cityId, or configKey
changes. No network, no SAMPLE data in the prayer/qibla path.

The concrete composition the apps use lives in the same package:

- `createPrayerScheduleController()` — a
  `PrayerScheduleController<PrayerDay>` whose calculator calls
  `calculatePrayerTimes(..., config: prayerConfigForKey(i.configKey))`.
- `prayerConfigForKey(configKey)` / `prayerConfigsByKey` — the
  configKey → `PrayerConfig` map (Egyptian, Muslim World League,
  Karachi, Umm al-Qura, Umm al-Qura Ramadan). Unknown keys throw
  `ArgumentError`; there is no silent default. Changing `configKey`
  changes the computed times (test: Cairo 2026-07-01 Fajr 04:12
  Egyptian vs 04:21 Muslim World League).
- `prayerInputsForCity(city:, date:, configKey:)` — builds inputs with
  the UTC offset resolved from `city.timezoneId` by
  `utcOffsetMinutesForCity`.
- `prayerNameAr(Prayer)` — Arabic row labels for the home screen.

## UTC offset from `City.timezoneId`

- `Africa/Cairo`: `egyptUtcOffsetMinutes(date)` from
  `sakina_prayer_logic` (UTC+2 winter, UTC+3 summer, Law 24/2023).
- Any other zone: this tree has no tz-database mechanism (no tz
  package; `City` carries only the `timezoneId` string), so the caller
  resolves the offset for that date, DST included, from platform tz
  data and passes `callerResolvedOffsetMinutes:` to
  `prayerInputsForCity` / `utcOffsetMinutesForCity`. Without it,
  `utcOffsetMinutesForCity` throws `UnsupportedError` instead of
  guessing a fixed offset. There is no placeholder resolver function.

## Screens

Both app composition roots (`apps/mobile/lib/main.dart`,
`apps/web/lib/main.dart`) hold the controller, refresh it with
`prayerInputsForCity` for the current city (default: Cairo), and pass
real values into `SakinaShell`:

- `SakinaHomeScreen(prayers:, nextPrayer:, nextPrayerTime:, cityName:,
  hijriLabel:)` — rows and next prayer from the computed `PrayerDay`
  (after Isha, next is tomorrow's Fajr), hijri from
  `HijriDate.fromGregorian`.
- `SakinaQiblaScreen(qiblaBearingDegrees:)` — from
  `qiblaBearingDegrees(city.lat, city.lng)`.

`SakinaSampleData` remains only in the Quran-index, adhkar, and
settings screens, still badged SAMPLE. It no longer contains prayer
times, a next prayer, or a qibla angle.

## Still open

- A reviewed city data pack / location picker to replace the default
  Cairo city, and a platform tz-data source for non-Cairo zones.
- Refresh triggers beyond rebuild (app resume, midnight timer,
  timezone/settings change) calling `controller.refresh` again.
