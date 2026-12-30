# sakina_prayer_logic

Local prayer times, qibla bearing and Umm al-Qura hijri date.
Pure Dart, no dependencies, **no network at runtime**.

Implements RESEARCH STEP 3 contracts:

- **§3.2 prayer/qibla** — `PrayerConfig` (`method_id`, `fajr_angle`,
  `isha_angle | isha_minutes_after_maghrib`, `asr_factor` 1|2,
  `tune_minutes`, `high_latitude_rule`). Default Egypt: Egyptian General
  Authority of Survey, Fajr 19.5°, Isha 17.5°, Asr factor 1 (Hanafi 2 is
  an option). Presets also for MWL 18/17, Karachi 18/18, Umm al-Qura
  18.5 + Isha Maghrib+90 (Ramadan 120). Output: local times +
  `nextPrayer` + stable notification key `date+prayer+city_id`.
  Qibla is the initial great-circle bearing to the Kaaba; without a
  trustworthy compass sensor the UI shows the numeric degree only.
- **§3.3 city** — `City` record as contracted. City coordinates are
  data-pack content (GeoNames candidate, Arabic names hand-reviewed,
  `reviewed=true` before release); this package ships no city list.
- **§3.5 hijri** — `islamic-umalqura` from a pinned local month-start
  table (1440–1470 AH), manual ±1 day adjustment for local sighting.
  Outside the table it throws rather than approximating.

Timezone (binding contract): the caller MUST pass the actual UTC
offset in force on the requested date, **including daylight saving
time** — a fixed offset is forbidden. Egypt is UTC+2 in winter and
UTC+3 under summer time (Law 24/2023, last Friday of April to the end
of the last Thursday of October), so a fixed +2 is one hour wrong for
roughly half the year. `egyptUtcOffsetMinutes(date)` resolves
`Africa/Cairo` locally; other zones are resolved by the caller from
platform tz data. The package never reads the system clock/timezone
itself.

AlAdhan (method=5) is a test reference only — see the delivery report
`docs/dev/SAKINA_PRAYER_QIBLA_HIJRI_DEV_DELIVERY.md` for the five-city
comparison table and minute differences.
