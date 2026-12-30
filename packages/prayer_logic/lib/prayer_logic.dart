/// Sakina — local prayer / qibla / hijri logic.
///
/// Implements RESEARCH STEP 3 contracts §3.2 (prayer & qibla), §3.3 (city)
/// and §3.5 (hijri). Everything here is computed on-device: no network,
/// no external API at runtime. AlAdhan (method=5) is a test reference only.
///
/// Timezone contract (binding, not a note): the caller MUST pass the
/// actual UTC offset in force on the requested date, **including
/// daylight saving time**, resolved from `timezone_id` via the platform
/// tz database. Passing a fixed offset is forbidden: Egypt is UTC+2 in
/// winter and UTC+3 under summer time (Law 24/2023: last Friday of
/// April to the end of the last Thursday of October), so a fixed +2
/// makes every prayer one hour wrong for roughly half the year.
/// For `Africa/Cairo`, [egyptUtcOffsetMinutes] resolves the offset
/// locally; for any other zone the caller resolves it from tz data.
/// This package never reads the system clock or device timezone by
/// itself, so travelling cannot silently shift times.
library;

import 'dart:math' as math;

enum Prayer { fajr, sunrise, dhuhr, asr, maghrib, isha }

enum HighLatitudeRule { angleBased, middleOfNight, oneSeventh }

/// Contract §3.2 `prayer_config`.
class PrayerConfig {
  final String methodId;
  final double fajrAngle;
  final double? ishaAngle;
  final int? ishaMinutesAfterMaghrib;
  final int asrFactor; // 1 = majority, 2 = Hanafi
  final Map<Prayer, int> tuneMinutes;
  final HighLatitudeRule highLatitudeRule;

  const PrayerConfig({
    required this.methodId,
    required this.fajrAngle,
    this.ishaAngle,
    this.ishaMinutesAfterMaghrib,
    this.asrFactor = 1,
    this.tuneMinutes = const {},
    this.highLatitudeRule = HighLatitudeRule.angleBased,
  }) : assert(asrFactor == 1 || asrFactor == 2),
       assert(ishaAngle != null || ishaMinutesAfterMaghrib != null);

  /// Default for Egypt: Egyptian General Authority of Survey 19.5 / 17.5.
  static const egyptian = PrayerConfig(
    methodId: 'egyptian_general_authority_of_survey',
    fajrAngle: 19.5,
    ishaAngle: 17.5,
  );

  static const muslimWorldLeague = PrayerConfig(
    methodId: 'muslim_world_league',
    fajrAngle: 18,
    ishaAngle: 17,
  );

  static const karachi = PrayerConfig(
    methodId: 'karachi',
    fajrAngle: 18,
    ishaAngle: 18,
  );

  /// Umm al-Qura: Fajr 18.5, Isha = Maghrib + 90 min (120 in Ramadan).
  static PrayerConfig ummAlQura({bool isRamadan = false}) => PrayerConfig(
    methodId: 'umm_al_qura',
    fajrAngle: 18.5,
    ishaMinutesAfterMaghrib: isRamadan ? 120 : 90,
  );

  PrayerConfig copyWith({int? asrFactor, Map<Prayer, int>? tuneMinutes}) =>
      PrayerConfig(
        methodId: methodId,
        fajrAngle: fajrAngle,
        ishaAngle: ishaAngle,
        ishaMinutesAfterMaghrib: ishaMinutesAfterMaghrib,
        asrFactor: asrFactor ?? this.asrFactor,
        tuneMinutes: tuneMinutes ?? this.tuneMinutes,
        highLatitudeRule: highLatitudeRule,
      );
}

/// Contract §3.3 `city`. Coordinates are data-pack content: a city ships
/// only when `reviewed` is true (Arabic name checked by hand).
class City {
  final String id;
  final String nameAr;
  final String nameEn;
  final String governorateAr;
  final double lat;
  final double lng;
  final String timezoneId;
  final String source;
  final bool reviewed;

  const City({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.governorateAr,
    required this.lat,
    required this.lng,
    required this.timezoneId,
    required this.source,
    required this.reviewed,
  });
}

/// UTC offset minutes for `Africa/Cairo` on [date], daylight saving
/// included: UTC+3 from the last Friday of April through the last
/// Thursday of October inclusive (Law 24/2023), UTC+2 otherwise.
/// The transition days themselves: the April Friday is already +3
/// (00:00 jumps to 01:00) and the October Thursday is still +3
/// (clocks go back at its end, 24:00 -> 23:00).
int egyptUtcOffsetMinutes(DateTime date) {
  // Calendar arithmetic on DateTime.utc only: subtracting a 24h
  // Duration from a local DateTime crosses DST transitions and lands
  // at 23:00 the previous day, which moved DST start a week early
  // on Africa/Cairo devices (invisible under UTC).
  DateTime lastWeekday(int month, int weekday) {
    var d = DateTime.utc(date.year, month + 1, 0); // last day of month
    while (d.weekday != weekday) {
      d = d.subtract(const Duration(days: 1));
    }
    return d;
  }

  final day = DateTime.utc(date.year, date.month, date.day);
  final dstStart = lastWeekday(4, DateTime.friday);
  final dstEnd = lastWeekday(10, DateTime.thursday);
  final inDst = !day.isBefore(dstStart) && !day.isAfter(dstEnd);
  return inDst ? 180 : 120;
}

double _rad(double deg) => deg * math.pi / 180;
double _deg(double rad) => rad * 180 / math.pi;
double _fix(double a, double b) => a - b * (a / b).floorToDouble();

class _Sun {
  final double declinationDeg;
  final double equationOfTimeHours;
  const _Sun(this.declinationDeg, this.equationOfTimeHours);
}

/// Low-precision solar position (the PrayTimes/NOAA formulation).
/// Accurate to well under a minute for prayer-time purposes.
_Sun _sunPosition(DateTime date, double dayFraction) {
  final jd = _julianDay(date.year, date.month, date.day) + dayFraction;
  final d = jd - 2451545.0;
  final g = _fix(357.529 + 0.98560028 * d, 360);
  final q = _fix(280.459 + 0.98564736 * d, 360);
  final l = _fix(
    q + 1.915 * math.sin(_rad(g)) + 0.020 * math.sin(_rad(2 * g)),
    360,
  );
  final e = 23.439 - 0.00000036 * d;
  var ra =
      _deg(
        math.atan2(math.cos(_rad(e)) * math.sin(_rad(l)), math.cos(_rad(l))),
      ) /
      15;
  ra = _fix(ra, 24);
  final decl = _deg(math.asin(math.sin(_rad(e)) * math.sin(_rad(l))));
  var eqt = q / 15 - ra;
  if (eqt > 12) eqt -= 24;
  if (eqt < -12) eqt += 24;
  return _Sun(decl, eqt);
}

double _julianDay(int y, int m, int d) {
  if (m <= 2) {
    y -= 1;
    m += 12;
  }
  final a = (y / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (y + 4716)).floor() +
      (30.6001 * (m + 1)).floor() +
      d +
      b -
      1524.5;
}

/// Hour-angle time (hours) at which the sun reaches [altitudeDeg].
/// Returns null when the sun never reaches that altitude that day
/// (high latitudes) — the caller applies the high-latitude rule.
double? _timeForAltitude({
  required DateTime date,
  required double lat,
  required double lng,
  required double utcOffsetHours,
  required double altitudeDeg,
  required bool morning,
  required double approxHours,
}) {
  final sun = _sunPosition(date, approxHours / 24 - utcOffsetHours / 24);
  final noon = 12 - sun.equationOfTimeHours - lng / 15 + utcOffsetHours;
  final cosH =
      (math.sin(_rad(altitudeDeg)) -
          math.sin(_rad(lat)) * math.sin(_rad(sun.declinationDeg))) /
      (math.cos(_rad(lat)) * math.cos(_rad(sun.declinationDeg)));
  if (cosH < -1 || cosH > 1) return null;
  final h = _deg(math.acos(cosH)) / 15;
  return morning ? noon - h : noon + h;
}

double _solarNoon(DateTime date, double lng, double utcOffsetHours) {
  final sun = _sunPosition(date, 0.5 - utcOffsetHours / 24);
  return 12 - sun.equationOfTimeHours - lng / 15 + utcOffsetHours;
}

/// One day's prayer times as local minutes from midnight (rounded),
/// contract §3.2 output. Recalculate when city/date/timezone changes.
class PrayerDay {
  final DateTime date;
  final Map<Prayer, int> minutes;
  const PrayerDay(this.date, this.minutes);

  String format(Prayer p) {
    final m = minutes[p]!;
    final hh = (m ~/ 60).toString().padLeft(2, '0');
    final mm = (m % 60).toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Next prayer after [nowMinutes] today, or null after Isha
  /// (caller then computes tomorrow's Fajr).
  Prayer? nextPrayer(int nowMinutes) {
    for (final p in Prayer.values) {
      if (p == Prayer.sunrise) continue; // sunrise is shown, not prayed
      if (minutes[p]! > nowMinutes) return p;
    }
    return null;
  }

  /// Stable notification key, contract §3.2: `date+prayer+city_id`.
  /// Scheduling the same key twice must replace, never duplicate.
  String notificationKey(Prayer p, String cityId) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}+${p.name}+$cityId';
}

PrayerDay calculatePrayerTimes({
  required double lat,
  required double lng,
  required DateTime date,
  required int utcOffsetMinutes,
  PrayerConfig config = PrayerConfig.egyptian,
}) {
  final tz = utcOffsetMinutes / 60;
  final noon = _solarNoon(date, lng, tz);

  double? at(double altitude, bool morning, double approx) => _timeForAltitude(
    date: date,
    lat: lat,
    lng: lng,
    utcOffsetHours: tz,
    altitudeDeg: altitude,
    morning: morning,
    approxHours: approx,
  );

  final sunrise = at(-0.833, true, 6)!;
  final sunset = at(-0.833, false, 18)!;
  var fajr = at(-config.fajrAngle, true, 5);
  double? isha = config.ishaAngle == null
      ? null
      : at(-config.ishaAngle!, false, 19);

  // High-latitude fallback (§3.2 high_latitude_rule).
  if (fajr == null || (config.ishaAngle != null && isha == null)) {
    final night = 24 - (sunset - sunrise);
    double portion(double angle) => switch (config.highLatitudeRule) {
      HighLatitudeRule.angleBased => angle / 60 * night,
      HighLatitudeRule.middleOfNight => night / 2,
      HighLatitudeRule.oneSeventh => night / 7,
    };
    fajr ??= sunrise - portion(config.fajrAngle);
    if (config.ishaAngle != null) {
      isha ??= sunset + portion(config.ishaAngle!);
    }
  }

  final sunAtAsr = _sunPosition(date, 15 / 24 - tz / 24);
  final asrAltitude = _deg(
    math.atan(
      1 /
          (config.asrFactor +
              math.tan(_rad((lat - sunAtAsr.declinationDeg).abs()))),
    ),
  );
  final asr = at(asrAltitude, false, 15)!;

  final maghrib = sunset;
  final ishaFinal = config.ishaMinutesAfterMaghrib != null
      ? maghrib + config.ishaMinutesAfterMaghrib! / 60
      : isha!;

  final raw = <Prayer, double>{
    Prayer.fajr: fajr,
    Prayer.sunrise: sunrise,
    Prayer.dhuhr: noon,
    Prayer.asr: asr,
    Prayer.maghrib: maghrib,
    Prayer.isha: ishaFinal,
  };
  final minutes = <Prayer, int>{
    for (final e in raw.entries)
      e.key: (e.value * 60).round() + (config.tuneMinutes[e.key] ?? 0),
  };
  return PrayerDay(DateTime(date.year, date.month, date.day), minutes);
}

/// Qibla: initial great-circle bearing from ([lat], [lng]) to the Kaaba,
/// degrees clockwise from true north (§3.2). Without a trustworthy
/// compass sensor the UI shows this number only, with calibration
/// guidance — never a confirmed arrow.
double qiblaBearingDegrees(double lat, double lng) {
  const kaabaLat = 21.4225;
  const kaabaLng = 39.8262;
  final dLng = _rad(kaabaLng - lng);
  final y = math.sin(dLng);
  final x =
      math.cos(_rad(lat)) * math.tan(_rad(kaabaLat)) -
      math.sin(_rad(lat)) * math.cos(dLng);
  return _fix(_deg(math.atan2(y, x)), 360);
}

/// Hijri date, contract §3.5: Umm al-Qura calendar (`islamic-umalqura`)
/// computed locally from a month-start table (1440–1470 AH), with a
/// manual ±1 day adjustment for local sighting (Egypt: Dar al-Ifta).
/// Occasions are built on the displayed (adjusted) date.
///
/// The table was generated once from the ICU `islamic-umalqura` calendar
/// and is pinned here as data; it is not fetched at runtime. Dates
/// outside 1440–1470 AH throw — extend the table, do not approximate.
class HijriDate {
  final int year;
  final int month;
  final int day;
  final int adjustmentDays;
  const HijriDate(this.year, this.month, this.day, {this.adjustmentDays = 0});

  static const monthNamesAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  String get monthNameAr => monthNamesAr[month - 1];

  /// Julian day numbers of the 1st of each month, 1440-01 .. 1470-12.
  static const _monthStartJdn = <int>[
    2458373,
    2458402,
    2458432,
    2458461,
    2458491,
    2458521,
    2458551,
    2458580,
    2458610,
    2458639,
    2458669,
    2458698,
    2458727,
    2458757,
    2458786,
    2458816,
    2458845,
    2458875,
    2458905,
    2458934,
    2458964,
    2458994,
    2459023,
    2459053,
    2459082,
    2459111,
    2459141,
    2459170,
    2459200,
    2459229,
    2459259,
    2459288,
    2459318,
    2459348,
    2459377,
    2459407,
    2459436,
    2459466,
    2459495,
    2459525,
    2459554,
    2459584,
    2459613,
    2459643,
    2459672,
    2459702,
    2459731,
    2459761,
    2459791,
    2459820,
    2459850,
    2459879,
    2459909,
    2459939,
    2459968,
    2459997,
    2460027,
    2460056,
    2460086,
    2460115,
    2460145,
    2460174,
    2460204,
    2460234,
    2460264,
    2460293,
    2460323,
    2460352,
    2460381,
    2460411,
    2460440,
    2460469,
    2460499,
    2460528,
    2460558,
    2460588,
    2460618,
    2460647,
    2460677,
    2460707,
    2460736,
    2460765,
    2460795,
    2460824,
    2460853,
    2460883,
    2460912,
    2460942,
    2460972,
    2461002,
    2461031,
    2461061,
    2461090,
    2461120,
    2461149,
    2461179,
    2461208,
    2461237,
    2461267,
    2461296,
    2461326,
    2461356,
    2461385,
    2461415,
    2461445,
    2461474,
    2461504,
    2461533,
    2461563,
    2461592,
    2461621,
    2461651,
    2461680,
    2461710,
    2461739,
    2461769,
    2461799,
    2461828,
    2461858,
    2461888,
    2461917,
    2461947,
    2461976,
    2462006,
    2462035,
    2462064,
    2462094,
    2462123,
    2462153,
    2462182,
    2462212,
    2462242,
    2462271,
    2462301,
    2462331,
    2462361,
    2462390,
    2462419,
    2462449,
    2462478,
    2462507,
    2462537,
    2462567,
    2462596,
    2462626,
    2462656,
    2462685,
    2462715,
    2462745,
    2462774,
    2462803,
    2462833,
    2462862,
    2462891,
    2462921,
    2462950,
    2462980,
    2463010,
    2463039,
    2463069,
    2463099,
    2463128,
    2463158,
    2463187,
    2463217,
    2463246,
    2463275,
    2463305,
    2463334,
    2463364,
    2463393,
    2463423,
    2463453,
    2463482,
    2463512,
    2463542,
    2463571,
    2463601,
    2463630,
    2463660,
    2463689,
    2463718,
    2463748,
    2463777,
    2463807,
    2463837,
    2463866,
    2463896,
    2463925,
    2463955,
    2463985,
    2464014,
    2464044,
    2464073,
    2464102,
    2464132,
    2464161,
    2464191,
    2464220,
    2464250,
    2464279,
    2464309,
    2464339,
    2464369,
    2464398,
    2464428,
    2464457,
    2464486,
    2464516,
    2464545,
    2464574,
    2464604,
    2464633,
    2464663,
    2464693,
    2464723,
    2464753,
    2464782,
    2464812,
    2464841,
    2464870,
    2464900,
    2464929,
    2464958,
    2464988,
    2465017,
    2465047,
    2465077,
    2465107,
    2465136,
    2465166,
    2465196,
    2465225,
    2465254,
    2465284,
    2465313,
    2465342,
    2465372,
    2465401,
    2465431,
    2465461,
    2465490,
    2465520,
    2465550,
    2465579,
    2465609,
    2465638,
    2465668,
    2465697,
    2465726,
    2465756,
    2465785,
    2465815,
    2465844,
    2465874,
    2465904,
    2465933,
    2465963,
    2465992,
    2466022,
    2466051,
    2466081,
    2466111,
    2466140,
    2466169,
    2466199,
    2466228,
    2466258,
    2466287,
    2466317,
    2466347,
    2466376,
    2466406,
    2466435,
    2466465,
    2466495,
    2466524,
    2466553,
    2466583,
    2466612,
    2466642,
    2466671,
    2466701,
    2466730,
    2466760,
    2466790,
    2466820,
    2466849,
    2466879,
    2466908,
    2466938,
    2466967,
    2466996,
    2467026,
    2467055,
    2467084,
    2467114,
    2467144,
    2467174,
    2467203,
    2467233,
    2467263,
    2467292,
    2467322,
    2467351,
    2467380,
    2467410,
    2467439,
    2467468,
    2467498,
    2467528,
    2467557,
    2467587,
    2467617,
    2467647,
    2467676,
    2467706,
    2467735,
    2467764,
    2467793,
    2467823,
    2467852,
    2467882,
    2467912,
    2467941,
    2467971,
    2468001,
    2468030,
    2468060,
    2468090,
    2468119,
    2468148,
    2468178,
    2468207,
    2468237,
    2468266,
    2468296,
    2468325,
    2468355,
    2468384,
    2468414,
    2468444,
    2468473,
    2468503,
    2468532,
    2468562,
    2468591,
    2468621,
    2468650,
    2468679,
    2468709,
    2468738,
    2468768,
    2468798,
    2468827,
    2468857,
    2468887,
    2468916,
    2468946,
    2468975,
    2469005,
    2469034,
    2469063,
    2469093,
    2469122,
    2469152,
    2469182,
    2469211,
    2469241,
    2469271,
    2469300,
    2469330,
  ];

  static HijriDate fromGregorian(DateTime date, {int adjustmentDays = 0}) {
    assert(adjustmentDays >= -1 && adjustmentDays <= 1);
    final jdn =
        (_julianDay(date.year, date.month, date.day) + 0.5).floor() +
        adjustmentDays;
    if (jdn < _monthStartJdn.first || jdn >= _monthStartJdn.last + 30) {
      throw RangeError(
        'Hijri table covers 1440-1470 AH; extend the table, '
        'do not approximate.',
      );
    }
    var lo = 0, hi = _monthStartJdn.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (_monthStartJdn[mid] <= jdn) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return HijriDate(
      1440 + lo ~/ 12,
      lo % 12 + 1,
      jdn - _monthStartJdn[lo] + 1,
      adjustmentDays: adjustmentDays,
    );
  }

  /// The date as one display line. Delegates to [formatHijriLabel] so the
  /// digits are formatted in exactly one place.
  @override
  String toString() => formatHijriLabel(this, arabicDigits: false);
}

/// The Hijri date as the single line the home screen shows, with the digits
/// following [arabicDigits] the same way [formatPrayerClock] does.
///
/// The two formatters are the only places a display number is turned into
/// text; both take the same flag, and the app passes it from one settings
/// record, so the clock and the Hijri line cannot disagree.
String formatHijriLabel(HijriDate date, {bool arabicDigits = true}) {
  final sign = date.adjustmentDays > 0 ? '+' : '';
  final text =
      '${date.day} ${date.monthNameAr} ${date.year} هـ'
      '${date.adjustmentDays == 0 ? '' : ' (تعديل يدوي $sign${date.adjustmentDays})'}';
  return arabicDigits ? toArabicIndicDigits(text) : text;
}

/// Egypt's governorate capitals as the first shipped city data pack.
///
/// Every entry is `Africa/Cairo`, so `egyptUtcOffsetMinutes` resolves the
/// DST-aware offset with no tz database. Coordinates are each capital's
/// centre to roughly 0.01° (about 1 km, a few seconds of prayer time);
/// they are not survey-grade and the pack is meant to be replaced by a
/// reviewed dataset. `reviewed` records that the Arabic name was checked
/// by hand, which is what the [City] contract asks for.
const egyptCities = <City>[
  City(
    id: 'cairo',
    nameAr: 'القاهرة',
    nameEn: 'Cairo',
    governorateAr: 'القاهرة',
    lat: 30.0444,
    lng: 31.2357,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'giza',
    nameAr: 'الجيزة',
    nameEn: 'Giza',
    governorateAr: 'الجيزة',
    lat: 30.0131,
    lng: 31.2089,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'alexandria',
    nameAr: 'الإسكندرية',
    nameEn: 'Alexandria',
    governorateAr: 'الإسكندرية',
    lat: 31.2001,
    lng: 29.9187,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'port_said',
    nameAr: 'بورسعيد',
    nameEn: 'Port Said',
    governorateAr: 'بورسعيد',
    lat: 31.2653,
    lng: 32.3019,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'suez',
    nameAr: 'السويس',
    nameEn: 'Suez',
    governorateAr: 'السويس',
    lat: 29.9668,
    lng: 32.5498,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'ismailia',
    nameAr: 'الإسماعيلية',
    nameEn: 'Ismailia',
    governorateAr: 'الإسماعيلية',
    lat: 30.5965,
    lng: 32.2715,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'damietta',
    nameAr: 'دمياط',
    nameEn: 'Damietta',
    governorateAr: 'دمياط',
    lat: 31.4165,
    lng: 31.8133,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'mansoura',
    nameAr: 'المنصورة',
    nameEn: 'Mansoura',
    governorateAr: 'الدقهلية',
    lat: 31.0409,
    lng: 31.3785,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'tanta',
    nameAr: 'طنطا',
    nameEn: 'Tanta',
    governorateAr: 'الغربية',
    lat: 30.7865,
    lng: 31.0004,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'zagazig',
    nameAr: 'الزقازيق',
    nameEn: 'Zagazig',
    governorateAr: 'الشرقية',
    lat: 30.5877,
    lng: 31.502,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'banha',
    nameAr: 'بنها',
    nameEn: 'Banha',
    governorateAr: 'القليوبية',
    lat: 30.4667,
    lng: 31.1833,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'kafr_el_sheikh',
    nameAr: 'كفر الشيخ',
    nameEn: 'Kafr El-Sheikh',
    governorateAr: 'كفر الشيخ',
    lat: 31.1107,
    lng: 30.9388,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'damanhour',
    nameAr: 'دمنهور',
    nameEn: 'Damanhour',
    governorateAr: 'البحيرة',
    lat: 31.0341,
    lng: 30.4682,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'fayoum',
    nameAr: 'الفيوم',
    nameEn: 'Fayoum',
    governorateAr: 'الفيوم',
    lat: 29.3084,
    lng: 30.8428,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'beni_suef',
    nameAr: 'بني سويف',
    nameEn: 'Beni Suef',
    governorateAr: 'بني سويف',
    lat: 29.0661,
    lng: 31.0994,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'minya',
    nameAr: 'المنيا',
    nameEn: 'Minya',
    governorateAr: 'المنيا',
    lat: 28.1099,
    lng: 30.7503,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'asyut',
    nameAr: 'أسيوط',
    nameEn: 'Asyut',
    governorateAr: 'أسيوط',
    lat: 27.1809,
    lng: 31.1837,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'sohag',
    nameAr: 'سوهاج',
    nameEn: 'Sohag',
    governorateAr: 'سوهاج',
    lat: 26.5591,
    lng: 31.6957,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'qena',
    nameAr: 'قنا',
    nameEn: 'Qena',
    governorateAr: 'قنا',
    lat: 26.1551,
    lng: 32.716,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'luxor',
    nameAr: 'الأقصر',
    nameEn: 'Luxor',
    governorateAr: 'الأقصر',
    lat: 25.6872,
    lng: 32.6396,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'aswan',
    nameAr: 'أسوان',
    nameEn: 'Aswan',
    governorateAr: 'أسوان',
    lat: 24.0889,
    lng: 32.8998,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'hurghada',
    nameAr: 'الغردقة',
    nameEn: 'Hurghada',
    governorateAr: 'البحر الأحمر',
    lat: 27.2579,
    lng: 33.8116,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'sharm_el_sheikh',
    nameAr: 'شرم الشيخ',
    nameEn: 'Sharm El-Sheikh',
    governorateAr: 'جنوب سيناء',
    lat: 27.9158,
    lng: 34.33,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'el_tor',
    nameAr: 'الطور',
    nameEn: 'El-Tor',
    governorateAr: 'جنوب سيناء',
    lat: 28.241,
    lng: 33.6222,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'arish',
    nameAr: 'العريش',
    nameEn: 'Arish',
    governorateAr: 'شمال سيناء',
    lat: 31.1316,
    lng: 33.7984,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'marsa_matrouh',
    nameAr: 'مرسى مطروح',
    nameEn: 'Marsa Matrouh',
    governorateAr: 'مطروح',
    lat: 31.3543,
    lng: 27.2373,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
  City(
    id: 'kharga',
    nameAr: 'الخارجة',
    nameEn: 'Kharga',
    governorateAr: 'الوادي الجديد',
    lat: 25.4514,
    lng: 30.5463,
    timezoneId: 'Africa/Cairo',
    source: 'governorate capital centre, ~0.01°',
    reviewed: true,
  ),
];

/// Id of the city the app starts on when nothing is stored yet.
const kDefaultCityId = 'cairo';

/// The [City] with [id], or null when the id is not in the shipped pack
/// (a stored id from a newer or older pack, for example).
City? cityById(String id) {
  for (final city in egyptCities) {
    if (city.id == id) return city;
  }
  return null;
}

/// Arabic-Indic digits, the default for an Egyptian reader.
const arabicIndicDigits = '٠١٢٣٤٥٦٧٨٩';

/// [value] with every ASCII digit replaced by its Arabic-Indic digit.
/// Non-digit characters (the colon, the ص/م suffix, a degree sign) are
/// left alone.
String toArabicIndicDigits(String value) => String.fromCharCodes(
  value.codeUnits.map((c) => c >= 0x30 && c <= 0x39 ? c + 0x660 - 0x30 : c),
);

/// A prayer time for display: [minutesFromMidnight] as a clock string.
///
/// 12-hour is the Egyptian default (`٥:١٨ ص`), 24-hour is available as a
/// setting (`٠٥:١٨`). Only the display changes: the computed minutes, and
/// [PrayerDay.format], stay as they were.
String formatPrayerClock(
  int minutesFromMidnight, {
  bool use24Hour = false,
  bool arabicDigits = true,
}) {
  final total = minutesFromMidnight % 1440;
  final hour24 = total ~/ 60;
  final minute = total % 60;
  final mm = minute.toString().padLeft(2, '0');
  final String text;
  if (use24Hour) {
    text = '${hour24.toString().padLeft(2, '0')}:$mm';
  } else {
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final suffix = hour24 < 12 ? 'ص' : 'م';
    text = '$hour12:$mm $suffix';
  }
  return arabicDigits ? toArabicIndicDigits(text) : text;
}
