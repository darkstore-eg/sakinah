import 'dart:math' as math;

import 'heading.dart';

/// What the qibla screen can honestly say about the compass.
enum CompassStatus {
  /// No sample yet: the screen shows the bearing only.
  waiting,

  /// Samples are arriving but the heading is still settling.
  calibrating,

  /// A heading is available and the needle can follow it.
  ready,

  /// The device reported no usable magnetometer, or the sensor failed.
  unavailable,
}

/// Turns a stream of raw samples into a stable heading.
///
/// Smoothing is a circular low-pass on the sine and cosine of the heading,
/// so averaging across 0°/360° does not swing the needle the long way
/// round. Sensor errors are reported as [CompassStatus.unavailable]; a
/// sample that yields no heading moves the status to
/// [CompassStatus.calibrating] rather than freezing a stale direction.
final class QiblaCompass {
  QiblaCompass({this.smoothing = 0.2, this.calibrationSamples = 4})
    : assert(smoothing > 0 && smoothing <= 1),
      assert(calibrationSamples >= 1);

  /// Weight of a new sample, 0-1. Lower is steadier, higher is snappier.
  final double smoothing;

  /// Accepted samples before the status becomes [CompassStatus.ready].
  final int calibrationSamples;

  double _sin = 0;
  double _cos = 0;
  int _accepted = 0;
  CompassStatus _status = CompassStatus.waiting;

  CompassStatus get status => _status;

  /// Smoothed heading in degrees clockwise from magnetic north, or null
  /// when there is nothing trustworthy to show.
  double? get headingDegrees {
    if (_accepted == 0) return null;
    final degrees = math.atan2(_sin, _cos) * 180 / math.pi;
    return (degrees + 360) % 360;
  }

  void addSample(CompassSample sample) {
    final heading = headingDegreesFromSample(sample);
    if (heading == null) {
      // An unusable sample is not a direction: say we are calibrating
      // instead of keeping the last one on screen.
      _status = CompassStatus.calibrating;
      return;
    }
    final radians = heading * math.pi / 180;
    final s = math.sin(radians);
    final c = math.cos(radians);
    if (_accepted == 0) {
      _sin = s;
      _cos = c;
    } else {
      _sin = _sin * (1 - smoothing) + s * smoothing;
      _cos = _cos * (1 - smoothing) + c * smoothing;
    }
    _accepted++;
    _status = _accepted >= calibrationSamples
        ? CompassStatus.ready
        : CompassStatus.calibrating;
  }

  /// The sensor is missing or reported an error.
  void markUnavailable() {
    _status = CompassStatus.unavailable;
    _sin = 0;
    _cos = 0;
    _accepted = 0;
  }
}
