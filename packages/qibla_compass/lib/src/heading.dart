import 'dart:math' as math;

/// One raw sensor sample.
///
/// [ax], [ay], [az] are the accelerometer readings in m/s², gravity
/// included, so a phone lying flat screen-up reads roughly (0, 0, +9.81).
/// [mx], [my], [mz] are the magnetometer readings in µT in the same device
/// axes (x right, y up the screen, z out of the screen).
final class CompassSample {
  const CompassSample({
    required this.ax,
    required this.ay,
    required this.az,
    required this.mx,
    required this.my,
    required this.mz,
  });

  final double ax;
  final double ay;
  final double az;
  final double mx;
  final double my;
  final double mz;

  /// The same sample with a hard-iron offset removed from the magnetic part.
  CompassSample withoutMagOffset(double x, double y, double z) =>
      CompassSample(ax: ax, ay: ay, az: az, mx: mx - x, my: my - y, mz: mz - z);

  double get gravityMagnitude => math.sqrt(ax * ax + ay * ay + az * az);

  double get fieldStrength => math.sqrt(mx * mx + my * my + mz * mz);

  @override
  String toString() => 'CompassSample(a: $ax, $ay, $az; m: $mx, $my, $mz)';
}

/// Which device axis the compass treats as "the direction the phone points".
///
/// A phone has no single pointing direction: held flat, it is the top of the
/// screen; held upright, the top of the screen is vertical and points at the
/// sky, so the direction the person is facing is out of the back of the
/// phone. Reading only the top of the screen — as this package used to — is
/// what made the needle swing at random once the phone was held up: near
/// vertical, that axis has no horizontal component left to measure, so the
/// angle is taken from noise.
enum CompassAxis {
  /// Up the screen (device +y). The pointing direction of a phone held flat.
  topOfScreen,

  /// Out of the back of the phone (device −z, the way the rear camera looks).
  /// The pointing direction of a phone held upright, and the direction the
  /// person holding it is facing.
  backOfScreen,
}

/// One sample resolved into the horizontal plane.
///
/// Both candidate pointing axes are measured, with the horizontality of each:
/// how much of that axis lies in the horizontal plane, 0 (pointing straight
/// up or down, no direction at all) to 1 (flat in the plane, best case).
/// The two axes are perpendicular, so at least one of them is always ≥ 0.707:
/// there is always a well conditioned axis to read, whichever way the phone
/// is held.
final class CompassFrame {
  const CompassFrame({
    required this.headingTopOfScreen,
    required this.headingBackOfScreen,
    required this.horizontalityTopOfScreen,
    required this.horizontalityBackOfScreen,
    required this.fieldStrength,
    required this.gravityMagnitude,
  });

  /// Degrees clockwise from magnetic north, 0..360.
  final double headingTopOfScreen;
  final double headingBackOfScreen;

  /// 0..1 for each axis, see [CompassFrame].
  final double horizontalityTopOfScreen;
  final double horizontalityBackOfScreen;

  /// Magnetic field strength in µT, and gravity in m/s², from this sample.
  final double fieldStrength;
  final double gravityMagnitude;

  double headingFor(CompassAxis axis) => switch (axis) {
        CompassAxis.topOfScreen => headingTopOfScreen,
        CompassAxis.backOfScreen => headingBackOfScreen,
      };

  double horizontalityFor(CompassAxis axis) => switch (axis) {
        CompassAxis.topOfScreen => horizontalityTopOfScreen,
        CompassAxis.backOfScreen => horizontalityBackOfScreen,
      };

  /// The axis with the most horizontal component: the one worth reading.
  CompassAxis get bestAxis =>
      horizontalityBackOfScreen > horizontalityTopOfScreen
          ? CompassAxis.backOfScreen
          : CompassAxis.topOfScreen;
}

/// Resolves one accelerometer + magnetometer sample into the horizontal
/// plane: the heading of the top of the screen and of the back of the phone,
/// and how well conditioned each of them is.
///
/// Tilt compensated: the magnetic field is projected onto the plane
/// perpendicular to gravity before either angle is taken. Returns null when
/// the sample cannot produce a direction at all (a zero gravity vector, or a
/// magnetic field with no horizontal component) instead of inventing one.
CompassFrame? frameFromSample(CompassSample sample) {
  final gLength = sample.gravityMagnitude;
  if (gLength < 1e-3) return null;

  // Unit vector pointing up out of the screen, in device coordinates.
  final ux = sample.ax / gLength;
  final uy = sample.ay / gLength;
  final uz = sample.az / gLength;

  // Magnetic north: the field minus its vertical part.
  final dot = sample.mx * ux + sample.my * uy + sample.mz * uz;
  var nx = sample.mx - dot * ux;
  var ny = sample.my - dot * uy;
  var nz = sample.mz - dot * uz;
  final nLength = math.sqrt(nx * nx + ny * ny + nz * nz);
  if (nLength < 1e-3) return null;
  nx /= nLength;
  ny /= nLength;
  nz /= nLength;

  // East = north × up, so north, east and up form a right handed frame.
  // For any device axis v, its heading is atan2(v·east, v·north).
  final ey = nz * ux - nx * uz;
  final ez = nx * uy - ny * ux;

  double degrees(double x, double y) {
    final value = math.atan2(x, y) * 180 / math.pi;
    return (value + 360) % 360;
  }

  // Top of the screen is device +y.
  final topNorth = ny;
  final topEast = ey;
  // Back of the phone is device −z.
  final backNorth = -nz;
  final backEast = -ez;

  return CompassFrame(
    headingTopOfScreen: degrees(topEast, topNorth),
    headingBackOfScreen: degrees(backEast, backNorth),
    // How much of each axis lies in the horizontal plane.
    horizontalityTopOfScreen: math.sqrt(1 - uy * uy),
    horizontalityBackOfScreen: math.sqrt(1 - uz * uz),
    fieldStrength: sample.fieldStrength,
    gravityMagnitude: gLength,
  );
}

/// Heading of the top of the device, in degrees clockwise from magnetic
/// north (0 = north, 90 = east), from one accelerometer + magnetometer
/// sample.
///
/// Kept for callers that only ever read the top of the screen. It returns
/// null when the sample cannot produce a heading, and it is *not* safe to
/// read on a phone held upright: there the top of the screen has no
/// horizontal direction, so the number is noise. Use [frameFromSample] and
/// [CompassAxis] for that case.
double? headingDegreesFromSample(CompassSample sample) =>
    frameFromSample(sample)?.headingTopOfScreen;
