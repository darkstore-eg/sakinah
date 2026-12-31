import 'dart:math' as math;

import 'package:sakina_qibla_compass/qibla_compass.dart';
import 'package:test/test.dart';

/// A synthetic sample for a device whose top points at [yawDegrees]
/// clockwise from north, tilted [pitchDegrees] about its own x axis and
/// rolled [rollDegrees] about its own y axis.
///
/// Built by rotating the device axes in a world frame (x east, y north,
/// z up) and projecting the world gravity and magnetic field onto them,
/// which is what the sensors report. [hardIron] adds the fixed offset a
/// phone's own magnet and a magnetic case put on the magnetometer.
CompassSample sampleFor({
  required double yawDegrees,
  double pitchDegrees = 0,
  double rollDegrees = 0,
  double horizontalField = 22,
  double verticalField = 40,
  List<double> hardIron = const [0, 0, 0],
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
    mx: dot(field, x) + hardIron[0],
    my: dot(field, y) + hardIron[1],
    mz: dot(field, z) + hardIron[2],
  );
}

/// [sample] with sensor noise: accelerometer in m/s², magnetometer in µT,
/// each uniform in ±[accelNoise] and ±[magNoise].
CompassSample withNoise(
  CompassSample sample,
  math.Random random, {
  double accelNoise = 0.05,
  double magNoise = 0.6,
}) {
  double n(double amplitude) => (random.nextDouble() * 2 - 1) * amplitude;
  return CompassSample(
    ax: sample.ax + n(accelNoise),
    ay: sample.ay + n(accelNoise),
    az: sample.az + n(accelNoise),
    mx: sample.mx + n(magNoise),
    my: sample.my + n(magNoise),
    mz: sample.mz + n(magNoise),
  );
}

/// Total angle the needle travels across [headings], in degrees: what a
/// person sees as shaking.
double travel(List<double> headings) {
  var total = 0.0;
  for (var i = 1; i < headings.length; i++) {
    var d = (headings[i] - headings[i - 1]) % 360;
    if (d > 180) d -= 360;
    if (d < -180) d += 360;
    total += d.abs();
  }
  return total;
}

double spread(List<double> headings) =>
    headings.reduce(math.max) - headings.reduce(math.min);

/// Feeds [count] samples of a phone at rest at [yawDegrees] and returns the
/// smoothed headings after a warm-up.
List<double> rest({
  required double yawDegrees,
  required double pitchDegrees,
  int count = 200,
  int warmUp = 20,
  int seed = 11,
  double magNoise = 0.6,
  List<double> hardIron = const [0, 0, 0],
  QiblaCompass? compass,
}) {
  final random = math.Random(seed);
  final filter = compass ?? QiblaCompass();
  final headings = <double>[];
  for (var i = 0; i < count; i++) {
    final sample = withNoise(
      sampleFor(
        yawDegrees: yawDegrees,
        pitchDegrees: pitchDegrees,
        hardIron: hardIron,
      ),
      random,
      magNoise: magNoise,
    );
    filter.addSample(sample, at: Duration(milliseconds: 200 * i));
    final heading = filter.headingDegrees;
    if (heading != null && i >= warmUp) headings.add(heading);
  }
  return headings;
}

/// The orientations a person sweeps through turning the phone over and over
/// in front of them: every axis sees the full range of the field, which is
/// what the offset estimate needs.
Iterable<CompassSample> figureEight({
  List<double> hardIron = const [0, 0, 0],
}) sync* {
  for (var yaw = 0; yaw < 360; yaw += 10) {
    for (final pitch in [-90.0, -45.0, 0.0, 45.0, 90.0]) {
      yield sampleFor(
        yawDegrees: yaw.toDouble(),
        pitchDegrees: pitch,
        hardIron: hardIron,
      );
    }
  }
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

  group('pointing axis', () {
    test('a flat phone points with the top of the screen', () {
      final frame = frameFromSample(sampleFor(yawDegrees: 137))!;
      expect(frame.bestAxis, CompassAxis.topOfScreen);
      expect(frame.horizontalityTopOfScreen, closeTo(1, 0.001));
      expect(frame.headingTopOfScreen, closeTo(137, 0.01));
    });

    test('an upright phone points with the back of the phone', () {
      final frame = frameFromSample(
        sampleFor(yawDegrees: 137, pitchDegrees: 90),
      )!;
      // The top of the screen is vertical: no horizontal direction left.
      expect(frame.horizontalityTopOfScreen, closeTo(0, 0.001));
      expect(frame.horizontalityBackOfScreen, closeTo(1, 0.001));
      expect(frame.bestAxis, CompassAxis.backOfScreen);
      // Holding the phone up and facing 137°, the back of the phone points
      // at 137°, which is the direction the person is facing.
      expect(frame.headingBackOfScreen, closeTo(137, 0.01));
    });

    test('one of the two axes is always well conditioned', () {
      for (var pitch = -90.0; pitch <= 90; pitch += 5) {
        for (var roll = -90.0; roll <= 90; roll += 15) {
          final frame = frameFromSample(
            sampleFor(yawDegrees: 200, pitchDegrees: pitch, rollDegrees: roll),
          )!;
          final best = math.max(
            frame.horizontalityTopOfScreen,
            frame.horizontalityBackOfScreen,
          );
          expect(best, greaterThan(0.707), reason: 'pitch $pitch roll $roll');
        }
      }
    });
  });

  group('a noisy phone in a room', () {
    test('noise barely moves the needle, and is not called interference', () {
      final compass = QiblaCompass(calibrationSamples: 1);
      final random = math.Random(11);
      final headings = <double>[];
      // The app's own rate: one sample every 66 ms, with 2 uT of
      // magnetometer noise, which is an ordinary phone in an ordinary room.
      for (var i = 0; i < 240; i++) {
        compass.addSample(
          withNoise(sampleFor(yawDegrees: 137), random, magNoise: 2.0),
          at: Duration(milliseconds: 66 * i),
        );
        headings.add(compass.headingDegrees!);
      }
      final after = headings.skip(20).toList();
      expect(compass.status, CompassStatus.ready);
      expect(compass.quality, isNot(CompassQuality.poor));
      // What the eye sees is the size of one step and how often it happens,
      // not the range over a quarter of a minute.
      var biggestStep = 0.0;
      for (var i = 1; i < after.length; i++) {
        biggestStep = math.max(biggestStep, travel([after[i - 1], after[i]]));
      }
      expect(
        biggestStep,
        lessThan(3),
        reason: 'no jump big enough to read as a twitch',
      );
      expect(spread(after), lessThan(6));
      expect(travel(after), lessThan(16));
    });

    test('a single bad sample is absorbed instead of moving the needle', () {
      final compass = QiblaCompass(calibrationSamples: 1);
      for (var i = 0; i < 20; i++) {
        compass.addSample(
          sampleFor(yawDegrees: 137),
          at: Duration(milliseconds: 66 * i),
        );
      }
      final before = compass.headingDegrees!;
      // One sample pointing the other way: a magnetometer glitch.
      compass.addSample(
        sampleFor(yawDegrees: 300),
        at: const Duration(milliseconds: 66 * 21),
      );
      expect(compass.headingDegrees!, closeTo(before, 0.6));
      expect(compass.quality, isNot(CompassQuality.poor));
      expect(compass.status, CompassStatus.ready);
      // And the phone carries on as if nothing happened.
      for (var i = 22; i < 40; i++) {
        compass.addSample(
          sampleFor(yawDegrees: 137),
          at: Duration(milliseconds: 66 * i),
        );
      }
      expect(compass.headingDegrees!, closeTo(137, 1.5));
    });

    test('a real turn still goes through the outlier gate', () {
      final compass = QiblaCompass(calibrationSamples: 1);
      for (var i = 0; i < 20; i++) {
        compass.addSample(
          sampleFor(yawDegrees: 0),
          at: Duration(milliseconds: 66 * i),
        );
      }
      // Turning fast: 90 degrees in three samples.
      for (var i = 20; i < 40; i++) {
        final yaw = math.min(90.0, (i - 20) * 30.0);
        compass.addSample(
          sampleFor(yawDegrees: yaw),
          at: Duration(milliseconds: 66 * i),
        );
      }
      expect(compass.headingDegrees!, closeTo(90, 8));
      expect(compass.status, CompassStatus.ready);
    });
  });

  group('needle travel', () {
    test('the shortest arc crosses north the short way', () {
      expect(shortestArcDegrees(from: 358, to: 2), closeTo(4, 1e-9));
      expect(shortestArcDegrees(from: 2, to: 358), closeTo(-4, 1e-9));
      expect(shortestArcDegrees(from: 10, to: 200), closeTo(-170, 1e-9));
      expect(shortestArcDegrees(from: 136, to: 136), closeTo(0, 1e-9));
    });

    test(
      'a change of pointing axis turns the needle instead of snapping it',
      () {
        final compass = QiblaCompass(calibrationSamples: 1);
        for (var i = 0; i < 40; i++) {
          compass.addSample(
            sampleFor(yawDegrees: 137, pitchDegrees: 0),
            at: Duration(milliseconds: 66 * i),
          );
        }
        expect(compass.headingDegrees!, closeTo(137, 1));

        // Tilting the phone from flat to 60° hands the reading to the other
        // axis. The two axes disagree there, and the needle used to jump
        // straight to the new one.
        var previous = compass.headingDegrees!;
        var biggestStep = 0.0;
        for (var i = 40; i < 90; i++) {
          compass.addSample(
            sampleFor(yawDegrees: 137, pitchDegrees: 60),
            at: Duration(milliseconds: 66 * i),
          );
          final now = compass.headingDegrees!;
          biggestStep = math.max(biggestStep, travel([previous, now]));
          previous = now;
        }
        expect(biggestStep, lessThan(20), reason: 'no snap on the axis change');
        expect(compass.headingDegrees!, closeTo(137, 2));
        expect(compass.quality, CompassQuality.good);
      },
    );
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
      final compass = QiblaCompass(calibrationSamples: 1);
      compass.addSample(sampleFor(yawDegrees: 0));
      expect(compass.headingDegrees!, closeTo(0, 0.5));
      compass.addSample(sampleFor(yawDegrees: 40));
      final first = compass.headingDegrees!;
      expect(first, greaterThan(0));
      expect(first, lessThan(40));
      for (var i = 0; i < 40; i++) {
        compass.addSample(sampleFor(yawDegrees: 40));
      }
      // The needle stops inside one deadband of the true value.
      expect(compass.headingDegrees!, closeTo(40, 1.5));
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

    test('the sample interval sets the smoothing, not the sample count', () {
      double afterGap(Duration gap) {
        final compass = QiblaCompass(calibrationSamples: 1);
        compass.addSample(sampleFor(yawDegrees: 0), at: Duration.zero);
        compass.addSample(sampleFor(yawDegrees: 90), at: gap);
        return compass.headingDegrees!;
      }

      // One sample at 20 ms barely moves the needle; one sample 400 ms later
      // covers most of the 90° step.
      expect(afterGap(const Duration(milliseconds: 20)), lessThan(15));
      expect(afterGap(const Duration(milliseconds: 400)), greaterThan(45));
    });

    test('declination turns magnetic north into true north', () {
      final compass = QiblaCompass(
        calibrationSamples: 1,
        declinationDegrees: 4.5,
      );
      compass.addSample(sampleFor(yawDegrees: 100));
      expect(compass.headingDegrees!, closeTo(104.5, 0.5));
    });
  });

  group('holding the phone the way the bug report did', () {
    test('upright: the needle holds still instead of swinging', () {
      // The reported bug: "البوصلة بتتحرك حركة سريعة وعشوائية". An upright
      // phone used to read the top of the screen, which is vertical there,
      // so the heading came out of noise and covered the whole circle.
      final compass = QiblaCompass();
      final headings = rest(
        yawDegrees: 137,
        pitchDegrees: 90,
        compass: compass,
      );
      expect(headings, isNotEmpty);
      expect(
        spread(headings),
        lessThan(6),
        reason: 'smoothed heading should stay put, got ${spread(headings)}°',
      );
      expect(
        travel(headings),
        lessThan(20),
        reason: 'the needle should not travel, got ${travel(headings)}°',
      );
      expect(compass.status, CompassStatus.ready);
      expect(compass.quality, CompassQuality.good);
      expect(compass.headingDegrees!, closeTo(137, 6));
    });

    test('nearly upright at 80° is steady too', () {
      final headings = rest(yawDegrees: 137, pitchDegrees: 80);
      expect(spread(headings), lessThan(6));
    });

    test('flat and tilted both stay steady', () {
      for (final pitch in [0.0, 30.0, 45.0]) {
        final headings = rest(yawDegrees: 137, pitchDegrees: pitch);
        expect(spread(headings), lessThan(6), reason: 'pitch $pitch');
      }
    });

    test('the old top-of-screen reading is what was broken', () {
      // Documents the defect this change fixes: at 90° the raw single
      // sample heading is meaningless, so no amount of smoothing on it
      // could have helped.
      final random = math.Random(3);
      final raw = <double>[];
      for (var i = 0; i < 50; i++) {
        final sample = withNoise(
          sampleFor(yawDegrees: 137, pitchDegrees: 90),
          random,
        );
        raw.add(headingDegreesFromSample(sample)!);
      }
      expect(spread(raw), greaterThan(180));
    });
  });

  group('noise and jitter', () {
    test('a deadband hides noise that is too small to see', () {
      final headings = rest(yawDegrees: 137, pitchDegrees: 0, magNoise: 0.2);
      expect(
        travel(headings),
        lessThan(1),
        reason: 'tiny noise must not move the needle at all',
      );
    });

    test('a real turn still comes through the deadband', () {
      final compass = QiblaCompass(calibrationSamples: 1);
      // Turn 30° in 1° steps: every step is below the deadband, and the
      // needle must still end up 30° round.
      for (var yaw = 0; yaw <= 30; yaw++) {
        compass.addSample(
          sampleFor(yawDegrees: yaw.toDouble()),
          at: Duration(milliseconds: 200 * yaw),
        );
      }
      for (var i = 0; i < 20; i++) {
        compass.addSample(
          sampleFor(yawDegrees: 30),
          at: Duration(milliseconds: 200 * (31 + i)),
        );
      }
      expect(compass.headingDegrees!, closeTo(30, 1.5));
    });

    test('smoothing across 0/360 does not swing the needle round', () {
      final compass = QiblaCompass(calibrationSamples: 1);
      final headings = <double>[];
      for (var i = 0; i < 60; i++) {
        final yaw = i.isEven ? 358.0 : 2.0;
        compass.addSample(
          sampleFor(yawDegrees: yaw),
          at: Duration(milliseconds: 200 * i),
        );
        headings.add(compass.headingDegrees!);
      }
      // Every reading is near 0, not near 180: the short way round.
      for (final heading in headings.skip(5)) {
        final nearZero = math.min(heading, 360 - heading);
        expect(nearZero, lessThan(10), reason: 'heading $heading');
      }
      expect(travel(headings), lessThan(20));
    });
  });

  group('honest about a bad reading', () {
    test('a magnetometer jumping between opposite readings is unreliable', () {
      final compass = QiblaCompass();
      for (var i = 0; i < 40; i++) {
        compass.addSample(
          sampleFor(yawDegrees: i.isEven ? 0 : 180),
          at: Duration(milliseconds: 200 * i),
        );
      }
      expect(compass.quality, CompassQuality.poor);
      expect(compass.status, CompassStatus.unreliable);
    });

    test('a field far outside the earth range is poor, not smoothed over', () {
      final compass = QiblaCompass(calibrationSamples: 1);
      for (var i = 0; i < 40; i++) {
        final sample = sampleFor(yawDegrees: 137);
        compass.addSample(
          CompassSample(
            ax: sample.ax,
            ay: sample.ay,
            az: sample.az,
            mx: sample.mx * 6,
            my: sample.my * 6,
            mz: sample.mz * 6,
          ),
          at: Duration(milliseconds: 200 * i),
        );
      }
      expect(compass.quality, CompassQuality.poor);
      expect(compass.status, CompassStatus.unreliable);
    });

    test('a dropped sensor says calibrating and recovers', () {
      final compass = QiblaCompass(calibrationSamples: 2);
      compass.addSample(sampleFor(yawDegrees: 137));
      compass.addSample(sampleFor(yawDegrees: 137));
      expect(compass.status, CompassStatus.ready);
      compass.addSample(
        const CompassSample(ax: 0, ay: 0, az: 0, mx: 0, my: 0, mz: 0),
      );
      expect(compass.status, CompassStatus.calibrating);
      compass.addSample(sampleFor(yawDegrees: 137));
      compass.addSample(sampleFor(yawDegrees: 137));
      expect(compass.status, CompassStatus.ready);
    });
  });

  group('hard-iron calibration', () {
    test('turning the phone finds the offset a magnet adds', () {
      const offset = [7.0, -12.0, 18.0];
      final calibration = MagnetometerCalibration();
      for (final sample in figureEight(hardIron: offset)) {
        calibration.add(sample);
      }
      expect(calibration.isComplete, isTrue);
      expect(calibration.offset.x, closeTo(offset[0], 0.5));
      expect(calibration.offset.y, closeTo(offset[1], 0.5));
      expect(calibration.offset.z, closeTo(offset[2], 0.5));

      // With the offset removed, a flat reading is the true heading again.
      final corrected = calibration.apply(
        sampleFor(yawDegrees: 137, hardIron: offset),
      );
      expect(headingDegreesFromSample(corrected)!, closeTo(137, 0.5));
      // Without it, the same reading is wrong by a wide margin.
      final uncorrected = headingDegreesFromSample(
        sampleFor(yawDegrees: 137, hardIron: offset),
      )!;
      expect((uncorrected - 137).abs(), greaterThan(5));
    });

    test('a phone lying still never claims to be calibrated', () {
      final calibration = MagnetometerCalibration();
      final random = math.Random(5);
      for (var i = 0; i < 200; i++) {
        calibration.add(withNoise(sampleFor(yawDegrees: 137), random));
      }
      expect(calibration.isComplete, isFalse);
      expect(calibration.offset.x, 0);
      expect(calibration.offset.y, 0);
      expect(calibration.offset.z, 0);
    });

    test('the compass corrects its own heading once calibrated', () {
      const offset = [7.0, -12.0, 18.0];
      final compass = QiblaCompass();
      // Turn the phone over first: the same samples the calibration needs.
      var t = 0;
      for (final sample in figureEight(hardIron: offset)) {
        compass.addSample(sample, at: Duration(milliseconds: 200 * t));
        t++;
      }
      expect(compass.isCalibrated, isTrue);
      // Now hold still facing 137°: the heading is the real one, not the
      // one the offset would give.
      final random = math.Random(9);
      for (var i = 0; i < 40; i++) {
        compass.addSample(
          withNoise(sampleFor(yawDegrees: 137, hardIron: offset), random),
          at: Duration(milliseconds: 200 * (t + i)),
        );
      }
      expect(compass.headingDegrees!, closeTo(137, 6));
    });
  });
}
