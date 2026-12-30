import 'package:sakina_qibla_compass/qibla_compass.dart';
import 'package:test/test.dart';

/// The official WMM2025 test values, published by NOAA/NCEI with the model
/// (`WMM2025_TEST_VALUES.txt`): date, height above the WGS84 ellipsoid in km,
/// geodetic latitude, longitude, then X, Y, Z, H, F (nT), inclination and
/// declination (degrees).
///
/// These are the model authors' own reference values, so matching them is
/// what "this implementation is correct" means.
const _official =
    <
      (
        double,
        double,
        double,
        double,
        double,
        double,
        double,
        double,
        double,
        double,
        double,
      )
    >[
      (
        2025.0,
        0.0,
        80.0,
        0.0,
        6521.6,
        145.9,
        54791.5,
        6523.2,
        55178.5,
        83.21,
        1.28,
      ),
      (
        2025.0,
        0.0,
        0.0,
        120.0,
        39677.8,
        -109.6,
        -10580.2,
        39677.9,
        41064.3,
        -14.93,
        -0.16,
      ),
      (
        2025.0,
        0.0,
        -80.0,
        240.0,
        6117.5,
        15751.9,
        -52022.5,
        16898.1,
        54698.2,
        -72.0,
        68.78,
      ),
      (
        2025.0,
        100.0,
        80.0,
        0.0,
        6216.0,
        92.4,
        52598.8,
        6216.7,
        52964.9,
        83.26,
        0.85,
      ),
      (
        2025.0,
        100.0,
        0.0,
        120.0,
        37688.6,
        -96.2,
        -10152.1,
        37688.7,
        39032.1,
        -15.08,
        -0.15,
      ),
      (
        2025.0,
        100.0,
        -80.0,
        240.0,
        5907.6,
        14780.3,
        -49540.7,
        15917.1,
        52035.0,
        -72.19,
        68.21,
      ),
      (
        2027.5,
        0.0,
        80.0,
        0.0,
        6500.8,
        294.5,
        54869.4,
        6507.5,
        55253.9,
        83.24,
        2.59,
      ),
      (
        2027.5,
        0.0,
        0.0,
        120.0,
        39701.6,
        -167.4,
        -10381.8,
        39702.0,
        41036.9,
        -14.65,
        -0.24,
      ),
      (
        2027.5,
        0.0,
        -80.0,
        240.0,
        6200.7,
        15730.3,
        -51783.7,
        16908.3,
        54474.2,
        -71.92,
        68.49,
      ),
      (
        2027.5,
        100.0,
        80.0,
        0.0,
        6196.7,
        233.8,
        52670.5,
        6201.1,
        53034.3,
        83.29,
        2.16,
      ),
      (
        2027.5,
        100.0,
        0.0,
        120.0,
        37711.5,
        -148.7,
        -9969.8,
        37711.8,
        39007.4,
        -14.81,
        -0.23,
      ),
      (
        2027.5,
        100.0,
        -80.0,
        240.0,
        5984.0,
        14760.1,
        -49317.7,
        15927.0,
        51825.7,
        -72.1,
        67.93,
      ),
    ];

void main() {
  group('World Magnetic Model 2025', () {
    test('matches every official test value', () {
      expect(_official, hasLength(12));
      for (final row in _official) {
        final (
          date,
          height,
          lat,
          lon,
          x,
          y,
          z,
          h,
          f,
          inclination,
          declination,
        ) = row;
        final field = magneticFieldAt(
          latitudeDegrees: lat,
          longitudeDegrees: lon,
          decimalYear: date,
          heightKm: height,
        );
        final label = '${date}y ${lat}N ${lon}E ${height}km';
        expect(field.north, closeTo(x, 0.2), reason: 'X at $label');
        expect(field.east, closeTo(y, 0.2), reason: 'Y at $label');
        expect(field.down, closeTo(z, 0.2), reason: 'Z at $label');
        expect(
          field.horizontalIntensity,
          closeTo(h, 0.2),
          reason: 'H at $label',
        );
        expect(field.totalIntensity, closeTo(f, 0.2), reason: 'F at $label');
        expect(
          field.inclinationDegrees,
          closeTo(inclination, 0.02),
          reason: 'I at $label',
        );
        if (declination.isFinite) {
          expect(
            field.declinationDegrees,
            closeTo(declination, 0.02),
            reason: 'D at $label',
          );
        }
      }
    });

    test('Cairo, as NOAA\'s own reference program computes it', () {
      // Cross-checked against the reference implementation NOAA ships
      // (geomag, WMM2025.COF) for 30.0444N 31.2357E at 2027.0:
      // X 31038.5, Y 2593.4, Z 31138.7, H 31146.6, F 44042.4 nT,
      // D 4 deg 47 min east, I 45 deg 0 min.
      final field = magneticFieldAt(
        latitudeDegrees: 30.0444,
        longitudeDegrees: 31.2357,
        decimalYear: 2027.0,
      );
      expect(field.north, closeTo(31038.5, 1));
      expect(field.east, closeTo(2593.4, 1));
      expect(field.down, closeTo(31138.7, 1));
      expect(field.totalIntensity, closeTo(44042.4, 1));
      expect(field.declinationDegrees, closeTo(4.783, 0.02));
      expect(field.inclinationDegrees, closeTo(45.0, 0.05));
    });

    test('declination changes with place, which is why it is computed', () {
      double d(double lat, double lon) => magneticDeclinationDegrees(
        latitudeDegrees: lat,
        longitudeDegrees: lon,
        decimalYear: 2026.5,
      );
      // Cairo, Mecca, Istanbul, Jakarta: degrees apart, not a constant.
      final cairo = d(30.0444, 31.2357);
      final mecca = d(21.4225, 39.8262);
      final istanbul = d(41.0082, 28.9784);
      final jakarta = d(-6.2088, 106.8456);
      expect((cairo - mecca).abs(), greaterThan(1.0));
      expect((cairo - istanbul).abs(), greaterThan(1));
      expect((jakarta - cairo).abs(), greaterThan(1));
      // Everything in Egypt is within a few degrees of the Cairo value.
      expect(d(31.2001, 29.9187), closeTo(cairo, 1.0));
    });

    test('the decimal year of an instant is the year plus its fraction', () {
      expect(decimalYearOf(DateTime.utc(2026, 1, 1)), closeTo(2026.0, 1e-9));
      expect(decimalYearOf(DateTime.utc(2026, 7, 2)), closeTo(2026.5, 0.01));
    });
  });
}
