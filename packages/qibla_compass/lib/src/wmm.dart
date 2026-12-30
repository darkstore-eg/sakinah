import 'dart:math' as math;

/// The earth's magnetic field at a place and time, from the World Magnetic
/// Model.
///
/// A phone's magnetometer measures the direction of the local magnetic field,
/// which points at magnetic north, not at true north. The angle between the
/// two — the declination — is what turns a magnetic heading into the true
/// bearing a qibla is measured from. It is not a constant: it changes with
/// place, with date, and by degrees between one country and the next.
///
/// This is the official NOAA/NCEI WMM2025 model (degree and order 12, valid
/// 2025.0-2030.0), computed on the device: no network, no lookup table of
/// cities, no key. The algorithm is a direct port of NOAA's published
/// reference implementation, and `test/wmm_test.dart` checks it against the
/// official WMM2025 test values shipped with the model.
final class MagneticField {
  const MagneticField({
    required this.declinationDegrees,
    required this.inclinationDegrees,
    required this.totalIntensity,
    required this.horizontalIntensity,
    required this.north,
    required this.east,
    required this.down,
  });

  /// Angle from true north to magnetic north, degrees east (positive) or
  /// west (negative). Add it to a magnetic heading to get a true one.
  final double declinationDegrees;

  /// Angle of the field below the horizontal, degrees.
  final double inclinationDegrees;

  /// Field strength, nT.
  final double totalIntensity;
  final double horizontalIntensity;

  /// North, east and down components of the field, nT.
  final double north;
  final double east;
  final double down;
}

/// The epoch the coefficient set is anchored to, decimal year.
const wmmEpoch = 2025.0;

/// The last year this coefficient set is valid for.
const wmmValidUntil = 2030.0;

/// The field at a geodetic position and a decimal year, [heightKm] above the
/// WGS84 ellipsoid (the phone is at about 0).
///
/// [decimalYear] outside [wmmEpoch]..[wmmValidUntil] is computed anyway, with
/// the model's secular variation extrapolated; callers that care should
/// compare it first.
MagneticField magneticFieldAt({
  required double latitudeDegrees,
  required double longitudeDegrees,
  required double decimalYear,
  double heightKm = 0,
}) {
  const maxord = 12;
  const a = 6378.137;
  const b = 6356.7523142;
  const re = 6371.2;
  const a2 = a * a;
  const b2 = b * b;
  const c2 = a2 - b2;
  const a4 = a2 * a2;
  const b4 = b2 * b2;
  const c4 = a4 - b4;
  const dtr = math.pi / 180;

  final model = _model;
  final c = model.c;
  final cd = model.cd;
  final k = model.k;
  final fn = model.fn;
  final fm = model.fm;

  final dt = decimalYear - wmmEpoch;

  final rlat = latitudeDegrees * dtr;
  final rlon = longitudeDegrees * dtr;
  final srlat = math.sin(rlat);
  final crlat = math.cos(rlat);
  final srlon = math.sin(rlon);
  final crlon = math.cos(rlon);
  final srlat2 = srlat * srlat;
  final crlat2 = crlat * crlat;

  final sp = List<double>.filled(maxord + 1, 0);
  final cp = List<double>.filled(maxord + 1, 0);
  cp[0] = 1;
  sp[1] = srlon;
  cp[1] = crlon;
  for (var m = 2; m <= maxord; m++) {
    sp[m] = sp[1] * cp[m - 1] + cp[1] * sp[m - 1];
    cp[m] = cp[1] * cp[m - 1] - sp[1] * sp[m - 1];
  }

  // Geodetic to geocentric spherical coordinates.
  final q = math.sqrt(a2 - c2 * srlat2);
  final q1 = heightKm * q;
  final q2 = ((q1 + a2) / (q1 + b2)) * ((q1 + a2) / (q1 + b2));
  final ct = srlat / math.sqrt(q2 * crlat2 + srlat2);
  final st = math.sqrt(1 - ct * ct);
  final r2 = heightKm * heightKm + 2 * q1 + (a4 - c4 * srlat2) / (q * q);
  final r = math.sqrt(r2);
  final d = math.sqrt(a2 * crlat2 + b2 * srlat2);
  final ca = (heightKm + d) / r;
  final sa = c2 * crlat * srlat / (r * d);

  final aor = re / r;
  var ar = aor * aor;
  var br = 0.0;
  var bt = 0.0;
  var bp = 0.0;
  var bpp = 0.0;

  final p =
      List.generate(maxord + 1, (_) => List<double>.filled(maxord + 1, 0));
  final dp = List.generate(
    maxord + 1,
    (_) => List<double>.filled(maxord + 1, 0),
  );
  final pp = List<double>.filled(maxord + 1, 0);
  pp[0] = 1;
  p[0][0] = 1;

  for (var n = 1; n <= maxord; n++) {
    ar *= aor;
    for (var m = 0; m <= n; m++) {
      // Unnormalized associated Legendre polynomials and their derivatives.
      if (n == m) {
        p[m][n] = st * p[m - 1][n - 1];
        dp[m][n] = st * dp[m - 1][n - 1] + ct * p[m - 1][n - 1];
      } else if (n == 1 && m == 0) {
        p[0][1] = ct * p[0][0];
        dp[0][1] = ct * dp[0][0] - st * p[0][0];
      } else {
        if (m > n - 2) {
          p[m][n - 2] = 0;
          dp[m][n - 2] = 0;
        }
        p[m][n] = ct * p[m][n - 1] - k[m][n] * p[m][n - 2];
        dp[m][n] =
            ct * dp[m][n - 1] - st * p[m][n - 1] - k[m][n] * dp[m][n - 2];
      }

      // Time adjusted Gauss coefficients.
      final tc = c[m][n] + dt * cd[m][n];
      final tcm = m == 0 ? 0.0 : c[n][m - 1] + dt * cd[n][m - 1];

      // Spherical harmonic expansion.
      final par = ar * p[m][n];
      final temp1 = m == 0 ? tc * cp[m] : tc * cp[m] + tcm * sp[m];
      final temp2 = m == 0 ? tc * sp[m] : tc * sp[m] - tcm * cp[m];
      bt -= ar * temp1 * dp[m][n];
      bp += fm[m] * temp2 * par;
      br += fn[n] * temp1 * par;

      // North and south geographic poles, where the east component is taken
      // from a different limit.
      if (st == 0 && m == 1) {
        pp[n] = n == 1 ? pp[n - 1] : ct * pp[n - 1] - k[m][n] * pp[n - 2];
        bpp += fm[m] * temp2 * ar * pp[n];
      }
    }
  }
  bp = st == 0 ? bpp : bp / st;

  // Spherical to geodetic.
  final bx = -bt * ca - br * sa;
  final by = bp;
  final bz = bt * sa - br * ca;

  final bh = math.sqrt(bx * bx + by * by);
  return MagneticField(
    declinationDegrees: math.atan2(by, bx) / dtr,
    inclinationDegrees: math.atan2(bz, bh) / dtr,
    totalIntensity: math.sqrt(bh * bh + bz * bz),
    horizontalIntensity: bh,
    north: bx,
    east: by,
    down: bz,
  );
}

/// Declination in degrees east at a place and date: the angle to add to a
/// magnetic heading to get a true one. See [magneticFieldAt].
double magneticDeclinationDegrees({
  required double latitudeDegrees,
  required double longitudeDegrees,
  required double decimalYear,
  double heightKm = 0,
}) =>
    magneticFieldAt(
      latitudeDegrees: latitudeDegrees,
      longitudeDegrees: longitudeDegrees,
      decimalYear: decimalYear,
      heightKm: heightKm,
    ).declinationDegrees;

/// The decimal year of an instant, which is what the model is defined in.
double decimalYearOf(DateTime time) {
  final year = time.year;
  final start = DateTime.utc(year);
  final end = DateTime.utc(year + 1);
  return year +
      (time.difference(start).inSeconds) / (end.difference(start).inSeconds);
}

/// The WMM2025 Gauss coefficients, exactly as published in `WMM2025.COF`:
/// degree n, order m, g, h, and their annual secular variation.
const _coefficients = <(int, int, double, double, double, double)>[
  (1, 0, -29351.8, 0.0, 12.0, 0.0),
  (1, 1, -1410.8, 4545.4, 9.7, -21.5),
  (2, 0, -2556.6, 0.0, -11.6, 0.0),
  (2, 1, 2951.1, -3133.6, -5.2, -27.7),
  (2, 2, 1649.3, -815.1, -8.0, -12.1),
  (3, 0, 1361.0, 0.0, -1.3, 0.0),
  (3, 1, -2404.1, -56.6, -4.2, 4.0),
  (3, 2, 1243.8, 237.5, 0.4, -0.3),
  (3, 3, 453.6, -549.5, -15.6, -4.1),
  (4, 0, 895.0, 0.0, -1.6, 0.0),
  (4, 1, 799.5, 278.6, -2.4, -1.1),
  (4, 2, 55.7, -133.9, -6.0, 4.1),
  (4, 3, -281.1, 212.0, 5.6, 1.6),
  (4, 4, 12.1, -375.6, -7.0, -4.4),
  (5, 0, -233.2, 0.0, 0.6, 0.0),
  (5, 1, 368.9, 45.4, 1.4, -0.5),
  (5, 2, 187.2, 220.2, 0.0, 2.2),
  (5, 3, -138.7, -122.9, 0.6, 0.4),
  (5, 4, -142.0, 43.0, 2.2, 1.7),
  (5, 5, 20.9, 106.1, 0.9, 1.9),
  (6, 0, 64.4, 0.0, -0.2, 0.0),
  (6, 1, 63.8, -18.4, -0.4, 0.3),
  (6, 2, 76.9, 16.8, 0.9, -1.6),
  (6, 3, -115.7, 48.8, 1.2, -0.4),
  (6, 4, -40.9, -59.8, -0.9, 0.9),
  (6, 5, 14.9, 10.9, 0.3, 0.7),
  (6, 6, -60.7, 72.7, 0.9, 0.9),
  (7, 0, 79.5, 0.0, -0.0, 0.0),
  (7, 1, -77.0, -48.9, -0.1, 0.6),
  (7, 2, -8.8, -14.4, -0.1, 0.5),
  (7, 3, 59.3, -1.0, 0.5, -0.8),
  (7, 4, 15.8, 23.4, -0.1, 0.0),
  (7, 5, 2.5, -7.4, -0.8, -1.0),
  (7, 6, -11.1, -25.1, -0.8, 0.6),
  (7, 7, 14.2, -2.3, 0.8, -0.2),
  (8, 0, 23.2, 0.0, -0.1, 0.0),
  (8, 1, 10.8, 7.1, 0.2, -0.2),
  (8, 2, -17.5, -12.6, 0.0, 0.5),
  (8, 3, 2.0, 11.4, 0.5, -0.4),
  (8, 4, -21.7, -9.7, -0.1, 0.4),
  (8, 5, 16.9, 12.7, 0.3, -0.5),
  (8, 6, 15.0, 0.7, 0.2, -0.6),
  (8, 7, -16.8, -5.2, -0.0, 0.3),
  (8, 8, 0.9, 3.9, 0.2, 0.2),
  (9, 0, 4.6, 0.0, -0.0, 0.0),
  (9, 1, 7.8, -24.8, -0.1, -0.3),
  (9, 2, 3.0, 12.2, 0.1, 0.3),
  (9, 3, -0.2, 8.3, 0.3, -0.3),
  (9, 4, -2.5, -3.3, -0.3, 0.3),
  (9, 5, -13.1, -5.2, 0.0, 0.2),
  (9, 6, 2.4, 7.2, 0.3, -0.1),
  (9, 7, 8.6, -0.6, -0.1, -0.2),
  (9, 8, -8.7, 0.8, 0.1, 0.4),
  (9, 9, -12.9, 10.0, -0.1, 0.1),
  (10, 0, -1.3, 0.0, 0.1, 0.0),
  (10, 1, -6.4, 3.3, 0.0, 0.0),
  (10, 2, 0.2, 0.0, 0.1, -0.0),
  (10, 3, 2.0, 2.4, 0.1, -0.2),
  (10, 4, -1.0, 5.3, -0.0, 0.1),
  (10, 5, -0.6, -9.1, -0.3, -0.1),
  (10, 6, -0.9, 0.4, 0.0, 0.1),
  (10, 7, 1.5, -4.2, -0.1, 0.0),
  (10, 8, 0.9, -3.8, -0.1, -0.1),
  (10, 9, -2.7, 0.9, -0.0, 0.2),
  (10, 10, -3.9, -9.1, -0.0, -0.0),
  (11, 0, 2.9, 0.0, 0.0, 0.0),
  (11, 1, -1.5, 0.0, -0.0, -0.0),
  (11, 2, -2.5, 2.9, 0.0, 0.1),
  (11, 3, 2.4, -0.6, 0.0, -0.0),
  (11, 4, -0.6, 0.2, 0.0, 0.1),
  (11, 5, -0.1, 0.5, -0.1, -0.0),
  (11, 6, -0.6, -0.3, 0.0, -0.0),
  (11, 7, -0.1, -1.2, -0.0, 0.1),
  (11, 8, 1.1, -1.7, -0.1, -0.0),
  (11, 9, -1.0, -2.9, -0.1, 0.0),
  (11, 10, -0.2, -1.8, -0.1, 0.0),
  (11, 11, 2.6, -2.3, -0.1, 0.0),
  (12, 0, -2.0, 0.0, 0.0, 0.0),
  (12, 1, -0.2, -1.3, 0.0, -0.0),
  (12, 2, 0.3, 0.7, -0.0, 0.0),
  (12, 3, 1.2, 1.0, -0.0, -0.1),
  (12, 4, -1.3, -1.4, -0.0, 0.1),
  (12, 5, 0.6, -0.0, -0.0, -0.0),
  (12, 6, 0.6, 0.6, 0.1, -0.0),
  (12, 7, 0.5, -0.1, -0.0, -0.0),
  (12, 8, -0.1, 0.8, 0.0, 0.0),
  (12, 9, -0.4, 0.1, 0.0, -0.0),
  (12, 10, -0.2, -1.0, -0.1, -0.0),
  (12, 11, -1.3, 0.1, -0.0, 0.0),
  (12, 12, -0.7, 0.2, -0.1, -0.1),
];

/// The coefficient set converted once into the form the recursion needs:
/// unnormalized Gauss coefficients, the Legendre recursion constants, and
/// the degree and order weights.
final class _WmmModel {
  _WmmModel() {
    const maxord = 12;
    for (final (n, m, g, h, gd, hd) in _coefficients) {
      if (n > maxord) continue;
      c[m][n] = g;
      cd[m][n] = gd;
      if (m != 0) {
        c[n][m - 1] = h;
        cd[n][m - 1] = hd;
      }
    }

    // Convert Schmidt normalized coefficients to unnormalized.
    final snorm = List.generate(
      maxord + 1,
      (_) => List<double>.filled(maxord + 1, 0),
    );
    snorm[0][0] = 1;
    fm[0] = 0;
    for (var n = 1; n <= maxord; n++) {
      snorm[0][n] = snorm[0][n - 1] * (2 * n - 1) / n;
      var j = 2;
      for (var m = 0; m <= n; m++) {
        k[m][n] = (((n - 1) * (n - 1)) - (m * m)) / ((2 * n - 1) * (2 * n - 3));
        if (m > 0) {
          final flnmj = ((n - m + 1) * j) / (n + m);
          snorm[m][n] = snorm[m - 1][n] * math.sqrt(flnmj);
          j = 1;
          c[n][m - 1] *= snorm[m][n];
          cd[n][m - 1] *= snorm[m][n];
        }
        c[m][n] *= snorm[m][n];
        cd[m][n] *= snorm[m][n];
      }
      fn[n] = (n + 1).toDouble();
      fm[n] = n.toDouble();
    }
    k[1][1] = 0;
  }

  final c = List.generate(13, (_) => List<double>.filled(13, 0));
  final cd = List.generate(13, (_) => List<double>.filled(13, 0));
  final k = List.generate(13, (_) => List<double>.filled(13, 0));
  final fn = List<double>.filled(13, 0);
  final fm = List<double>.filled(13, 0);
}

final _model = _WmmModel();
