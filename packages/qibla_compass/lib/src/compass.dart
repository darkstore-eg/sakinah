import 'dart:math' as math;

import 'calibration.dart';
import 'heading.dart';
import 'needle.dart';

/// What the qibla screen can honestly say about the compass.
enum CompassStatus {
  /// No sample yet: the screen shows the bearing only.
  waiting,

  /// Samples are arriving but the heading is still settling.
  calibrating,

  /// A heading is available and the needle can follow it.
  ready,

  /// Samples are arriving but they do not agree with each other: the reading
  /// is not a direction yet, so the screen must not present it as one.
  unreliable,

  /// The device reported no usable magnetometer, or the sensor failed.
  unavailable,
}

/// How much the compass trusts the current heading.
enum CompassQuality {
  /// Field strength, gravity and sample-to-sample agreement are all normal.
  good,

  /// Usable, but something is off: a weak or strong field, a shaking phone,
  /// or a few jumps between samples.
  fair,

  /// The heading is not a direction: the field is far outside the earth's
  /// range, the accelerometer is not reading gravity, or the samples keep
  /// jumping. The screen must say so rather than draw a confident needle.
  poor,
}

/// Turns a stream of raw samples into a stable heading.
///
/// Four things happen here, and each of them fixes a way a raw compass
/// misbehaves:
///
/// * **Axis choice.** The phone has two pointing directions, the top of the
///   screen (flat in the hand) and the back of the phone (held upright).
///   Reading the top of the screen while the phone is upright is the
///   degenerate case that made the needle jump: that axis is vertical, so its
///   horizontal component is noise. This reads whichever axis is actually in
///   the horizontal plane, and only switches when the other one is clearly
///   better, so the needle does not flip back and forth.
/// * **Circular smoothing.** A low-pass on the sine and cosine of the angle,
///   weighted by the real time between samples, so averaging across 0°/360°
///   never swings the needle the long way round and the amount of smoothing
///   does not change with the sensor's sample rate.
/// * **A deadband.** Changes smaller than [deadbandDegrees] do not move the
///   needle, so sensor noise that cannot be seen is not drawn as movement.
///   A real turn still passes the deadband, because it is measured against
///   the smoothed angle, not the previous sample.
/// * **Quality.** Field strength, gravity and sample-to-sample agreement are
///   reported as [quality], and a reading that stays bad is reported as
///   [CompassStatus.unreliable] instead of being smoothed into looking
///   stable. A steady needle pointing the wrong way is worse than an honest
///   warning.
final class QiblaCompass {
  QiblaCompass({
    this.timeConstant = const Duration(milliseconds: 250),
    this.deadbandDegrees = 1.2,
    this.calibrationSamples = 4,
    this.declinationDegrees = 0,
    this.poorQualityAfter = const Duration(seconds: 3),
    this.axisSwitchMargin = 0.15,
    MagnetometerCalibration? calibration,
  }) : assert(timeConstant > Duration.zero),
       assert(deadbandDegrees >= 0 && deadbandDegrees < 45),
       assert(calibrationSamples >= 1),
       assert(axisSwitchMargin >= 0 && axisSwitchMargin < 0.5),
       _calibration = calibration ?? MagnetometerCalibration();

  /// How long the low-pass takes to cover most of a step, in time. Longer is
  /// steadier and slower to follow a real turn.
  ///
  /// At the app's 66 ms sample period, 250 ms gives a weight of
  /// 1 − e^(−66/250) ≈ 0.23 per sample: enough smoothing to hide sensor
  /// noise, short enough that the needle is not visibly behind the phone.
  /// 450 ms was the old value and it is what made the needle feel late.
  final Duration timeConstant;

  /// Heading changes smaller than this many degrees do not move the needle.
  final double deadbandDegrees;

  /// Accepted samples before the status becomes [CompassStatus.ready].
  final int calibrationSamples;

  /// Magnetic declination at the place being measured: degrees east of
  /// magnetic north, added to the measured heading to give true north, which
  /// is what a qibla bearing is measured from. Zero means "treat the
  /// measured heading as true", which is only right where the declination is
  /// zero.
  ///
  /// Not final: the app sets it from [magneticDeclinationDegrees] for the
  /// chosen city, and moves it when the city or the date changes. Changing it
  /// does not disturb the filter, because the filter works in magnetic
  /// degrees and the declination is added on the way out.
  double declinationDegrees;

  /// How long the reading must stay [CompassQuality.poor] before the status
  /// becomes [CompassStatus.unreliable].
  final Duration poorQualityAfter;

  /// How much better the other axis must be, in horizontality, before the
  /// pointing axis changes. Hysteresis: without it the needle jumps between
  /// the two axes when the phone passes 45°.
  final double axisSwitchMargin;

  /// Assumed gap between samples when the caller does not give one.
  static const nominalInterval = Duration(milliseconds: 200);

  /// Jumps larger than this between two samples are counted as flips: a
  /// deliberate turn is smooth, sensor trouble is not.
  static const _flipThresholdDegrees = 40.0;

  /// Small changes need two samples in a row before the needle follows them;
  /// anything this large is a real turn and moves it straight away.
  static const _confirmBelowDegrees = 5.0;

  /// How many flips within [_flipWindow] make the reading poor.
  static const _flipsForPoor = 3;
  static const _flipWindow = Duration(seconds: 2);

  final MagnetometerCalibration _calibration;

  double _sin = 0;
  double _cos = 0;
  double? _shown;
  int _accepted = 0;
  CompassStatus _status = CompassStatus.waiting;
  CompassQuality _quality = CompassQuality.good;
  CompassAxis? _axis;
  Duration? _lastAt;
  Duration? _poorSince;
  double? _rawHeading;

  /// Which way the last sample alone wanted the needle to move: +1 or -1
  /// clockwise, 0 when it did not ask. Two samples in a row have to agree
  /// before the needle actually moves; see [addSample].
  double _pendingSign = 0;
  final _flipTimes = <Duration>[];

  CompassStatus get status => _status;

  CompassQuality get quality => _quality;

  /// The axis currently being read, or null before the first sample.
  CompassAxis? get axis => _axis;

  /// The last single-sample heading, before smoothing, in degrees clockwise
  /// from magnetic north. Diagnostics and tests only: the screen shows
  /// [headingDegrees].
  double? get rawHeadingDegrees => _rawHeading;

  /// True once the phone has been turned enough to correct its own magnetic
  /// offset. Until then the heading is uncorrected, which is what the
  /// [CompassStatus.calibrating] and [CompassStatus.unreliable] states are
  /// there to say.
  bool get isCalibrated => _calibration.isComplete;

  /// Smoothed heading in degrees clockwise from true north (magnetic north
  /// plus [declinationDegrees]), or null when there is nothing trustworthy to
  /// show.
  ///
  /// This is the angle the needle is drawn at. It only moves once the
  /// smoothed heading has moved by at least [deadbandDegrees], so a phone
  /// that is not moving shows a needle that is not moving either.
  double? get headingDegrees {
    final shown = _shown;
    if (_accepted == 0 || shown == null) return null;
    return (shown + declinationDegrees + 720) % 360;
  }

  /// Feeds one sample. [at] is the sample's timestamp on any monotonic clock
  /// the caller likes; it sets the smoothing weight, so a burst of samples
  /// after a gap does not over-correct. When it is omitted the filter assumes
  /// [nominalInterval].
  void addSample(CompassSample sample, {Duration? at}) {
    _calibration.add(sample);
    final corrected = _calibration.apply(sample);
    final frame = frameFromSample(corrected);
    if (frame == null) {
      // An unusable sample is not a direction: say we are calibrating
      // instead of keeping the last one on screen.
      _status = CompassStatus.calibrating;
      return;
    }

    final now = at ?? (_lastAt ?? Duration.zero) + nominalInterval;
    final dt = _delta(now);
    _lastAt = now;

    final axis = _chooseAxis(frame);
    final heading = frame.headingFor(axis);

    final switched = axis != _axis;
    _trackQuality(frame, heading, now, switched: switched);
    _axis = axis;
    if (switched) _pendingSign = 0;
    final radians = heading * math.pi / 180;
    final s = math.sin(radians);
    final c = math.cos(radians);
    if (_accepted == 0) {
      // First sample: start from this reading.
      _sin = s;
      _cos = c;
      _shown = heading;
    } else {
      // A change of pointing axis is smoothed like any other change. It used
      // to snap the needle straight to the new reading, and because the two
      // axes disagree by tens of degrees near 45° of tilt, that snap is what
      // read as the needle spinning and then stopping. Both axes measure a
      // heading in the same frame, so the filter can carry the needle across
      // at its normal rate instead.
      final alpha = _alpha(dt);
      _sin = _sin * (1 - alpha) + s * alpha;
      _cos = _cos * (1 - alpha) + c * alpha;
      final shown = _shown;
      if (shown == null) {
        _shown = _filteredHeading;
      } else {
        // The needle moves when two samples in a row agree that it should.
        // A real turn keeps pointing the same way, so it passes on the second
        // sample; sensor noise swings either side of where the needle already
        // is, so it never passes at all. One sample alone used to be enough,
        // and at a faster sample rate that is what makes a still phone look
        // like a shaking needle.
        final delta = shortestArcDegrees(from: shown, to: _filteredHeading);
        final pastDeadband = delta.abs() >= deadbandDegrees;
        final agreed = _pendingSign != 0 && delta.sign == _pendingSign;
        // A step this big is a turn, not noise: it moves the needle at once.
        final step = delta.abs() >= _confirmBelowDegrees;
        if (pastDeadband && (step || agreed)) {
          _shown = _filteredHeading;
          _pendingSign = 0;
        } else {
          _pendingSign = pastDeadband ? delta.sign : 0;
        }
      }
    }
    _accepted++;
    _updateStatus(now);
  }

  /// The sensor is missing or reported an error.
  void markUnavailable() {
    _status = CompassStatus.unavailable;
    _sin = 0;
    _cos = 0;
    _accepted = 0;
    _axis = null;
    _shown = null;
    _lastAt = null;
    _poorSince = null;
    _rawHeading = null;
    _pendingSign = 0;
    _flipTimes.clear();
  }

  /// The smoothed heading in magnetic degrees: what the deadband compares
  /// a new sample against.
  double get _filteredHeading {
    final degrees = math.atan2(_sin, _cos) * 180 / math.pi;
    return (degrees + 360) % 360;
  }

  Duration _delta(Duration now) {
    final last = _lastAt;
    if (last == null) return nominalInterval;
    final gap = now - last;
    if (gap <= Duration.zero) return nominalInterval;
    const min = Duration(milliseconds: 10);
    const max = Duration(milliseconds: 1000);
    if (gap < min) return min;
    if (gap > max) return max;
    return gap;
  }

  /// Weight of a new sample for a gap of [dt]: one minus e^(−dt/τ).
  double _alpha(Duration dt) {
    final tau = timeConstant.inMicroseconds;
    final ratio = dt.inMicroseconds / tau;
    return (1 - math.exp(-ratio)).clamp(0.0, 1.0);
  }

  CompassAxis _chooseAxis(CompassFrame frame) {
    final current = _axis;
    if (current == null) return frame.bestAxis;
    final other = current == CompassAxis.topOfScreen
        ? CompassAxis.backOfScreen
        : CompassAxis.topOfScreen;
    // Switch only when the other axis is clearly better conditioned, so a
    // phone near 45° does not flip the needle between the two.
    return frame.horizontalityFor(other) >
            frame.horizontalityFor(current) + axisSwitchMargin
        ? other
        : current;
  }

  void _trackQuality(
    CompassFrame frame,
    double heading,
    Duration now, {
    bool switched = false,
  }) {
    final previous = _rawHeading;
    _rawHeading = heading;
    // A change of axis moves the heading without the phone turning, so it is
    // not a flip: counting it would call a good reading poor.
    if (!switched &&
        previous != null &&
        _circularDistance(heading, previous) > _flipThresholdDegrees) {
      _flipTimes.add(now);
    }
    _flipTimes.removeWhere((t) => now - t > _flipWindow);

    final field = frame.fieldStrength;
    final gravity = frame.gravityMagnitude;
    var quality = CompassQuality.good;
    if (field < 15 || field > 100 || gravity < 5 || gravity > 14) {
      quality = CompassQuality.poor;
    } else if (field < 20 ||
        field > 80 ||
        gravity < 8 ||
        gravity > 11 ||
        _flipTimes.isNotEmpty) {
      quality = CompassQuality.fair;
    }
    if (_flipTimes.length >= _flipsForPoor) quality = CompassQuality.poor;
    _quality = quality;
  }

  void _updateStatus(Duration now) {
    if (_quality == CompassQuality.poor) {
      _poorSince ??= now;
      if (now - _poorSince! >= poorQualityAfter) {
        _status = CompassStatus.unreliable;
        return;
      }
    } else {
      _poorSince = null;
    }
    if (_accepted < calibrationSamples) {
      _status = CompassStatus.calibrating;
      return;
    }
    _status = _quality == CompassQuality.poor
        ? CompassStatus.unreliable
        : CompassStatus.ready;
  }
}

/// Shortest angular distance between two headings, 0..180.
double _circularDistance(double a, double b) {
  final delta = (a - b) % 360;
  final wrapped = delta > 180 ? delta - 360 : delta;
  return wrapped.abs();
}
