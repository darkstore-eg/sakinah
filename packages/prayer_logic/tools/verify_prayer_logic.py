#!/usr/bin/env python3
"""Verification mirror of packages/prayer_logic/lib/prayer_logic.dart.

Same formulas, same constants, same Umm al-Qura month-start table.
Exists so the numbers in the delivery report are produced by running
code (evidence on the output itself), in environments without a Dart
SDK. The Dart package is the shipping code; this file is test tooling.
No network access.
"""
import math
from datetime import date, timedelta

PRAYERS = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]
KAABA = (21.4225, 39.8262)

# Julian day numbers of the 1st of each Umm al-Qura month, 1440-01..1470-12.
# Generated once from ICU `islamic-umalqura`; pinned as data, never fetched.
MONTH_START_JDN = [
    2458373,2458402,2458432,2458461,2458491,2458521,2458551,2458580,2458610,2458639,2458669,2458698,
    2458727,2458757,2458786,2458816,2458845,2458875,2458905,2458934,2458964,2458994,2459023,2459053,
    2459082,2459111,2459141,2459170,2459200,2459229,2459259,2459288,2459318,2459348,2459377,2459407,
    2459436,2459466,2459495,2459525,2459554,2459584,2459613,2459643,2459672,2459702,2459731,2459761,
    2459791,2459820,2459850,2459879,2459909,2459939,2459968,2459997,2460027,2460056,2460086,2460115,
    2460145,2460174,2460204,2460234,2460264,2460293,2460323,2460352,2460381,2460411,2460440,2460469,
    2460499,2460528,2460558,2460588,2460618,2460647,2460677,2460707,2460736,2460765,2460795,2460824,
    2460853,2460883,2460912,2460942,2460972,2461002,2461031,2461061,2461090,2461120,2461149,2461179,
    2461208,2461237,2461267,2461296,2461326,2461356,2461385,2461415,2461445,2461474,2461504,2461533,
    2461563,2461592,2461621,2461651,2461680,2461710,2461739,2461769,2461799,2461828,2461858,2461888,
    2461917,2461947,2461976,2462006,2462035,2462064,2462094,2462123,2462153,2462182,2462212,2462242,
    2462271,2462301,2462331,2462361,2462390,2462419,2462449,2462478,2462507,2462537,2462567,2462596,
    2462626,2462656,2462685,2462715,2462745,2462774,2462803,2462833,2462862,2462891,2462921,2462950,
    2462980,2463010,2463039,2463069,2463099,2463128,2463158,2463187,2463217,2463246,2463275,2463305,
    2463334,2463364,2463393,2463423,2463453,2463482,2463512,2463542,2463571,2463601,2463630,2463660,
    2463689,2463718,2463748,2463777,2463807,2463837,2463866,2463896,2463925,2463955,2463985,2464014,
    2464044,2464073,2464102,2464132,2464161,2464191,2464220,2464250,2464279,2464309,2464339,2464369,
    2464398,2464428,2464457,2464486,2464516,2464545,2464574,2464604,2464633,2464663,2464693,2464723,
    2464753,2464782,2464812,2464841,2464870,2464900,2464929,2464958,2464988,2465017,2465047,2465077,
    2465107,2465136,2465166,2465196,2465225,2465254,2465284,2465313,2465342,2465372,2465401,2465431,
    2465461,2465490,2465520,2465550,2465579,2465609,2465638,2465668,2465697,2465726,2465756,2465785,
    2465815,2465844,2465874,2465904,2465933,2465963,2465992,2466022,2466051,2466081,2466111,2466140,
    2466169,2466199,2466228,2466258,2466287,2466317,2466347,2466376,2466406,2466435,2466465,2466495,
    2466524,2466553,2466583,2466612,2466642,2466671,2466701,2466730,2466760,2466790,2466820,2466849,
    2466879,2466908,2466938,2466967,2466996,2467026,2467055,2467084,2467114,2467144,2467174,2467203,
    2467233,2467263,2467292,2467322,2467351,2467380,2467410,2467439,2467468,2467498,2467528,2467557,
    2467587,2467617,2467647,2467676,2467706,2467735,2467764,2467793,2467823,2467852,2467882,2467912,
    2467941,2467971,2468001,2468030,2468060,2468090,2468119,2468148,2468178,2468207,2468237,2468266,
    2468296,2468325,2468355,2468384,2468414,2468444,2468473,2468503,2468532,2468562,2468591,2468621,
    2468650,2468679,2468709,2468738,2468768,2468798,2468827,2468857,2468887,2468916,2468946,2468975,
    2469005,2469034,2469063,2469093,2469122,2469152,2469182,2469211,2469241,2469271,2469300,2469330,
]


def rad(d): return d * math.pi / 180
def deg(r): return r * 180 / math.pi
def fix(a, b): return a - b * math.floor(a / b)


def julian_day(y, m, d):
    if m <= 2:
        y -= 1
        m += 12
    a = y // 100
    b = 2 - a + a // 4
    return math.floor(365.25 * (y + 4716)) + math.floor(30.6001 * (m + 1)) + d + b - 1524.5


def sun_position(dt, day_fraction):
    jd = julian_day(dt.year, dt.month, dt.day) + day_fraction
    d = jd - 2451545.0
    g = fix(357.529 + 0.98560028 * d, 360)
    q = fix(280.459 + 0.98564736 * d, 360)
    l = fix(q + 1.915 * math.sin(rad(g)) + 0.020 * math.sin(rad(2 * g)), 360)
    e = 23.439 - 0.00000036 * d
    ra = fix(deg(math.atan2(math.cos(rad(e)) * math.sin(rad(l)), math.cos(rad(l)))) / 15, 24)
    decl = deg(math.asin(math.sin(rad(e)) * math.sin(rad(l))))
    eqt = q / 15 - ra
    if eqt > 12: eqt -= 24
    if eqt < -12: eqt += 24
    return decl, eqt


def time_for_altitude(dt, lat, lng, tz_h, altitude, morning, approx_h):
    decl, eqt = sun_position(dt, approx_h / 24 - tz_h / 24)
    noon = 12 - eqt - lng / 15 + tz_h
    cos_h = (math.sin(rad(altitude)) - math.sin(rad(lat)) * math.sin(rad(decl))) / (
        math.cos(rad(lat)) * math.cos(rad(decl)))
    if cos_h < -1 or cos_h > 1:
        return None
    h = deg(math.acos(cos_h)) / 15
    return noon - h if morning else noon + h


def calculate(lat, lng, dt, utc_offset_minutes, fajr_angle=19.5, isha_angle=17.5,
              isha_minutes=None, asr_factor=1, tune=None):
    tz = utc_offset_minutes / 60
    _, eqt = sun_position(dt, 0.5 - tz / 24)
    noon = 12 - eqt - lng / 15 + tz
    at = lambda alt, morning, approx: time_for_altitude(dt, lat, lng, tz, alt, morning, approx)
    sunrise = at(-0.833, True, 6)
    sunset = at(-0.833, False, 18)
    fajr = at(-fajr_angle, True, 5)
    isha = None if isha_angle is None else at(-isha_angle, False, 19)
    if fajr is None or (isha_angle is not None and isha is None):
        night = 24 - (sunset - sunrise)
        if fajr is None:
            fajr = sunrise - fajr_angle / 60 * night
        if isha_angle is not None and isha is None:
            isha = sunset + isha_angle / 60 * night
    decl, _ = sun_position(dt, 15 / 24 - tz / 24)
    asr_alt = deg(math.atan(1 / (asr_factor + math.tan(rad(abs(lat - decl))))))
    asr = at(asr_alt, False, 15)
    maghrib = sunset
    isha_final = maghrib + isha_minutes / 60 if isha_minutes is not None else isha
    raw = {"fajr": fajr, "sunrise": sunrise, "dhuhr": noon, "asr": asr,
           "maghrib": maghrib, "isha": isha_final}
    tune = tune or {}
    return {p: round(raw[p] * 60) + tune.get(p, 0) for p in PRAYERS}


def qibla(lat, lng):
    d_lng = rad(KAABA[1] - lng)
    y = math.sin(d_lng)
    x = math.cos(rad(lat)) * math.tan(rad(KAABA[0])) - math.sin(rad(lat)) * math.cos(d_lng)
    return fix(deg(math.atan2(y, x)), 360)


def hijri(dt, adjustment=0):
    assert -1 <= adjustment <= 1
    jdn = math.floor(julian_day(dt.year, dt.month, dt.day) + 0.5) + adjustment
    if jdn < MONTH_START_JDN[0] or jdn >= MONTH_START_JDN[-1] + 30:
        raise ValueError("outside 1440-1470 AH table")
    lo, hi = 0, len(MONTH_START_JDN) - 1
    while lo < hi:
        mid = (lo + hi + 1) // 2
        if MONTH_START_JDN[mid] <= jdn:
            lo = mid
        else:
            hi = mid - 1
    return (1440 + lo // 12, lo % 12 + 1, jdn - MONTH_START_JDN[lo] + 1)



def egypt_utc_offset_minutes(dt):
    """Africa/Cairo offset incl. DST (Law 24/2023): UTC+3 from the last
    Friday of April through the last Thursday of October inclusive."""
    def last_weekday(month, weekday):  # Monday=0 .. Sunday=6
        d = date(dt.year, month % 12 + 1, 1) - timedelta(days=1) if month < 12 else date(dt.year, 12, 31)
        while d.weekday() != weekday:
            d -= timedelta(days=1)
        return d
    dst_start = last_weekday(4, 4)   # Friday
    dst_end = last_weekday(10, 3)    # Thursday
    return 180 if dst_start <= dt <= dst_end else 120

def fmt(minutes):
    return f"{minutes // 60:02d}:{minutes % 60:02d}"


CITIES = [
    ("cairo", "القاهرة", 30.0444, 31.2357),
    ("alexandria", "الإسكندرية", 31.2001, 29.9187),
    ("beni_suef", "بني سويف", 29.0661, 31.0994),
    ("minya", "المنيا", 28.1099, 30.7503),
    ("aswan", "أسوان", 24.0889, 32.8998),
]


def main():
    dt = date(2026, 12, 30)
    print(f"date={dt} tz=Africa/Cairo UTC+2 method=egyptian 19.5/17.5 asr_factor=1")
    for cid, name, lat, lng in CITIES:
        t = calculate(lat, lng, dt, 120)
        assert [t[p] for p in PRAYERS] == sorted(t[p] for p in PRAYERS), cid
        print(cid, name, " ".join(f"{p}={fmt(t[p])}" for p in PRAYERS),
              f"qibla={qibla(lat, lng):.1f}")
    # Method variants / options
    cairo = calculate(30.0444, 31.2357, dt, 120)
    hanafi = calculate(30.0444, 31.2357, dt, 120, asr_factor=2)
    assert hanafi["asr"] > cairo["asr"], "Hanafi Asr must be later"
    uq = calculate(30.0444, 31.2357, dt, 120, fajr_angle=18.5,
                   isha_angle=None, isha_minutes=90)
    assert uq["isha"] - uq["maghrib"] == 90
    tuned = calculate(30.0444, 31.2357, dt, 120, tune={"fajr": 2})
    assert tuned["fajr"] - cairo["fajr"] == 2
    print(f"cairo hanafi asr={fmt(hanafi['asr'])} (majority {fmt(cairo['asr'])})")
    print(f"cairo umm_al_qura fajr={fmt(uq['fajr'])} isha={fmt(uq['isha'])} maghrib+90")
    # Qibla sanity: Cairo ~136 deg (south-east), Makkah itself undefined/0-ish not tested
    assert 135 < qibla(30.0444, 31.2357) < 137
    # Hijri: known anchors
    assert hijri(date(2018, 9, 11)) == (1440, 1, 1)
    h = hijri(dt)
    print(f"hijri {dt} = {h[0]}-{h[1]:02d}-{h[2]:02d} adjustment+1 -> {hijri(dt, 1)} adjustment-1 -> {hijri(dt, -1)}")
    # Next-prayer logic (mirror of PrayerDay.nextPrayer)
    nxt = next((p for p in PRAYERS if p != "sunrise" and cairo[p] > 12 * 60), None)
    print(f"next prayer after 12:00 cairo = {nxt} {fmt(cairo[nxt])}")
    # Egypt DST: binding offset contract (fixed +2 is forbidden)
    assert egypt_utc_offset_minutes(date(2026, 12, 30)) == 120
    assert egypt_utc_offset_minutes(date(2026, 7, 15)) == 180
    assert egypt_utc_offset_minutes(date(2026, 4, 23)) == 120
    assert egypt_utc_offset_minutes(date(2026, 4, 24)) == 180
    assert egypt_utc_offset_minutes(date(2026, 10, 29)) == 180
    assert egypt_utc_offset_minutes(date(2026, 10, 30)) == 120
    assert egypt_utc_offset_minutes(date(2027, 4, 29)) == 120
    assert egypt_utc_offset_minutes(date(2027, 4, 30)) == 180
    assert egypt_utc_offset_minutes(date(2027, 10, 28)) == 180
    assert egypt_utc_offset_minutes(date(2027, 10, 29)) == 120
    summer = date(2026, 7, 15)
    with_dst = calculate(30.0444, 31.2357, summer, egypt_utc_offset_minutes(summer))
    fixed = calculate(30.0444, 31.2357, summer, 120)
    assert all(with_dst[p] - fixed[p] == 60 for p in PRAYERS)
    print(f"cairo summer {summer} UTC+3", " ".join(f"{p}={fmt(with_dst[p])}" for p in PRAYERS))
    print(f"cairo summer {summer} fixed+2 (WRONG, shown for contrast)",
          " ".join(f"{p}={fmt(fixed[p])}" for p in PRAYERS))
    print("ALL CHECKS PASS")


if __name__ == "__main__":
    main()
