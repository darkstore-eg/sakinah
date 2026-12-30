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

  @override
  String toString() => 'CompassSample(a: $ax, $ay, $az; m: $mx, $my, $mz)';
}

/// Heading of the top of the device, in degrees clockwise from magnetic
/// north (0 = north, 90 = east), from one accelerometer + magnetometer
/// sample.
///
/// Tilt compensated: the magnetic field is projected onto the plane
/// perpendicular to gravity before the angle is taken, so the reading
/// holds while the phone is tilted. Returns null when the sample cannot
/// produce a heading (a zero gravity vector, or a magnetic field with no
/// horizontal component) instead of inventing a direction.
double? headingDegreesFromSample(CompassSample sample) {
  final gLength = math.sqrt(
    sample.ax * sample.ax + sample.ay * sample.ay + sample.az * sample.az,
  );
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

  // East = north × up, so the horizontal frame is right handed. The top
  // of the phone is device +y, so its components along north and east are
  // just the y parts of those two unit vectors.
  final northComponent = ny;
  final eastComponent = nz * ux - nx * uz;

  final degrees = math.atan2(eastComponent, northComponent) * 180 / math.pi;
  return (degrees + 360) % 360;
}
