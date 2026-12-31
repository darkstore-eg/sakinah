/// Rotation for the qibla needle, in degrees clockwise, relative to the
/// top of the screen.
///
/// The needle is drawn pointing up at 0, so the value is the qibla bearing
/// minus the device heading, wrapped to -180..180 to avoid a full spin
/// when the two cross 0°/360°.
double needleRotationDegrees({
  required double qiblaBearingDegrees,
  required double headingDegrees,
}) {
  var delta = (qiblaBearingDegrees - headingDegrees) % 360;
  if (delta > 180) delta -= 360;
  if (delta <= -180) delta += 360;
  return delta;
}

/// The shortest signed turn from [from] to [to], in -180..180 degrees.
///
/// Positive is clockwise. This is what an animated needle has to travel:
/// going 358° → 2° is +4°, not −356°, so the needle crosses north instead of
/// sweeping the long way round the dial.
double shortestArcDegrees({required double from, required double to}) {
  var delta = (to - from) % 360;
  if (delta > 180) delta -= 360;
  if (delta <= -180) delta += 360;
  return delta;
}

/// True when the device is pointing at the qibla within
/// [toleranceDegrees].
bool isFacingQibla({
  required double qiblaBearingDegrees,
  required double headingDegrees,
  double toleranceDegrees = 5,
}) =>
    needleRotationDegrees(
      qiblaBearingDegrees: qiblaBearingDegrees,
      headingDegrees: headingDegrees,
    ).abs() <=
    toleranceDegrees;
