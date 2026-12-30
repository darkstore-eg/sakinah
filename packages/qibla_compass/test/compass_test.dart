import 'dart:math' as math;

import 'package:sakina_qibla_compass/qibla_compass.dart';
import 'package:test/test.dart';

/// A synthetic sample for a device whose top points at [yawDegrees]
/// clockwise from north, tilted [pitchDegrees] about its own x axis and
/// rolled [rollDegrees] about its own y axis.
///
/// Built by rotating the device axes in a world frame (x east, y north,
/// z up) and projecting the world gravity and magnetic field onto them,
/// which is what the sensors report.
CompassSample sampleFor({
  required double yawDegrees,
  double pitchDegrees = 0,
  double rollDegrees = 0,
  double horizontalField = 22,
  double verticalField = 40,
}) {
  final yaw = yawDegrees * math.pi / 180;
  final pitch = pitchDegrees * math.pi / 180;
  final roll = rollDegrees * math.pi / 180;

  // Device axes in the world frame, starting flat facing north.
  var x = [math.cos(yaw), -math.sin(yaw), 0.0];
  var y = [math.sin(yaw), math.cos(yaw), 0.0];
  var z = [0.0, 0.0, 1.0];

  // Pitch: rotate about device x.
  var y2 = [
    y[0] * math.cos(pitch) + z[0] * math.sin(pitch),
    y[1] * math.cos(pitch) + z[1] * math.sin(pitch),
    y[2] * math.cos(pitch) + z[2] * math.sin(pitch),
  ];
  var z2 = [
    -y[0] * math.sin(pitch) + z[0] * math.cos(pitch),
    -y[1] * math.sin(pitch) + z[1] * math.cos(pitch),
    -y[2] * math.sin(pitch) + z[2] * math.cos(pitch),
  ];
  y = y2;
  z = z2;

  // Roll: rotate about device y.
  var x2 = [
    x[0] * math.cos(roll) - z[0] * math.sin(roll),
    x[1] * math.cos(roll) - z[1] * math.sin(roll),
    x[2] * math.cos(roll) - z[2] * math.sin(roll),
  ];
  z2 = [
    x[0] * math.sin(roll) + z[0] * math.cos(roll),
    x[1] * math.sin(roll) + z[1] * math.cos(roll),
    x[2] * math.sin(roll) + z[2] * math.cos(roll),
  ];
  x = x2;
  z = z2;

  const gravity = 9.81;
  final field = [0.0, horizontalField, -verticalField];

  double dot(List<double> a, List<double> b) =>
      a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

  return CompassSample(
    ax: gravity * dot([0, 0, 1], x),
    ay: gravity * dot([0, 0, 1], y),
    az: gravity * dot([0, 0, 1], z),
    mx: dot(field, x),
    my: dot(field, y),
    mz: dot(field, z),
  );
}

void main() {
  group('heading from one sample', () {
    test('flat phone facing north reads 0, east reads 90', () {
      expect(
        headingDegreesFromSample(sampleFor(yawDegrees: 0))!,
        closeTo(0, 0.01),
      );
      expect(
        headingDegreesFromSample(sampleFor(yawDegrees: 90))!,
        closeTo(90, 0.01),
      );
      expect(
        headingDegreesFromSample(sampleFor(yawDegrees: 180))!,
        closeTo(180, 0.01),
      );
      expect(
        headingDegreesFromSample(sampleFor(yawDegrees: 270))!,
        closeTo(270, 0.01),
      );
    });

    test('tilt does not change the heading', () {
      for (final pitch in [-60.0, -30.0, 30.0, 60.0]) {
        for (final roll in [-40.0, 0.0, 40.0]) {
          final heading = headingDegreesFromSample(
            sampleFor(yawDegrees: 137, pitchDegrees: pitch, rollDegrees: roll),
          );
          expect(heading, closeTo(137, 0.5), reason: 'pitch $pitch roll $roll');
        }
      }
    });

    test('a sample with no gravity or no horizontal field has no heading', () {
      expect(
        headingDegreesFromSample(
          const CompassSample(ax: 0, ay: 0, az: 0, mx: 1, my: 1, mz: 1),
        ),
        isNull,
      );
      // Field straight down the screen: no horizontal part at all.
      expect(
        headingDegreesFromSample(
          const CompassSample(ax: 0, ay: 0, az: 9.81, mx: 0, my: 0, mz: -40),
        ),
        isNull,
      );
    });
  });

  group('needle', () {
    test('needle points at the bearing relative to the heading', () {
      expect(
        needleRotationDegrees(qiblaBearingDegrees: 136, headingDegrees: 0),
        closeTo(136, 1e-9),
      );
      expect(
        needleRotationDegrees(qiblaBearingDegrees: 136, headingDegrees: 136),
        closeTo(0, 1e-9),
      );
      expect(
        needleRotationDegrees(qiblaBearingDegrees: 136, headingDegrees: 226),
        closeTo(-90, 1e-9),
      );
    });

    test('wrap-around never spins the long way', () {
      // Facing 350°, qibla at 20°: +30°, not -330°.
      expect(
        needleRotationDegrees(qiblaBearingDegrees: 20, headingDegrees: 350),
        closeTo(30, 1e-9),
      );
      expect(
        needleRotationDegrees(qiblaBearingDegrees: 350, headingDegrees: 10),
        closeTo(-20, 1e-9),
      );
    });

    test('facing check uses a tolerance', () {
      expect(
        isFacingQibla(qiblaBearingDegrees: 136, headingDegrees: 134),
        isTrue,
      );
      expect(
        isFacingQibla(qiblaBearingDegrees: 136, headingDegrees: 145),
        isFalse,
      );
    });
  });

  group('controller', () {
    test('waits, calibrates, then follows the samples', () {
      final compass = QiblaCompass(calibrationSamples: 3);
      expect(compass.status, CompassStatus.waiting);
      expect(compass.headingDegrees, isNull);

      compass.addSample(sampleFor(yawDegrees: 90));
      expect(compass.status, CompassStatus.calibrating);
      compass.addSample(sampleFor(yawDegrees: 90));
      compass.addSample(sampleFor(yawDegrees: 90));
      expect(compass.status, CompassStatus.ready);
      expect(compass.headingDegrees!, closeTo(90, 0.5));
    });

    test('smoothing moves toward a new heading without jumping', () {
      final compass = QiblaCompass(calibrationSamples: 1, smoothing: 0.25);
      compass.addSample(sampleFor(yawDegrees: 0));
      expect(compass.headingDegrees!, closeTo(0, 0.5));
      compass.addSample(sampleFor(yawDegrees: 40));
      final first = compass.headingDegrees!;
      expect(first, greaterThan(0));
      expect(first, lessThan(40));
      for (var i = 0; i < 40; i++) {
        compass.addSample(sampleFor(yawDegrees: 40));
      }
      expect(compass.headingDegrees!, closeTo(40, 0.5));
    });

    test('an unusable sample says calibrating, not a stale direction', () {
      final compass = QiblaCompass(calibrationSamples: 1);
      compass.addSample(sampleFor(yawDegrees: 10));
      expect(compass.status, CompassStatus.ready);
      compass.addSample(
        const CompassSample(ax: 0, ay: 0, az: 0, mx: 0, my: 0, mz: 0),
      );
      expect(compass.status, CompassStatus.calibrating);
    });

    test('no sensor is unavailable and clears the heading', () {
      final compass = QiblaCompass(calibrationSamples: 1);
      compass.addSample(sampleFor(yawDegrees: 10));
      compass.markUnavailable();
      expect(compass.status, CompassStatus.unavailable);
      expect(compass.headingDegrees, isNull);
    });
  });
}
