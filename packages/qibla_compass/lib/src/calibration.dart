import 'dart:math' as math;

import 'heading.dart';

/// Hard-iron calibration of the magnetometer, estimated while the phone is
/// turned.
///
/// A phone's own speaker magnet and any magnetic case add a fixed offset to
/// the field the sensor reports. That offset tilts the measured north and,
/// because it is fixed in the device frame, it swings the heading as the
/// phone turns: the needle follows the offset instead of the qibla. No amount
/// of smoothing can remove it, because the error is not noise.
///
/// While the phone turns, the reported field traces a sphere of radius equal
/// to the earth's field strength, centred on that offset. This fits the
/// sphere by least squares and takes its centre as the offset. The fit is
/// refused, not guessed, until the phone has actually been turned in enough
/// directions and the sphere is a believable size: an offset invented from
/// noise would be worse than none.
final class MagnetometerCalibration {
  MagnetometerCalibration({
    this.minSamples = 24,
    this.minAxisSpreadMicroTesla = 15,
    this.minRadiusMicroTesla = 15,
    this.maxRadiusMicroTesla = 90,
    this.maxRelativeResidual = 0.15,
    this.maxPoints = 600,
  });

  /// Readings needed before a fit is attempted at all.
  final int minSamples;

  /// Every axis must have swept at least this many µT, so a phone that was
  /// only waved slightly does not pass for a calibration.
  final double minAxisSpreadMicroTesla;

  /// Believable radius of the earth's field, in µT. A fit outside this range
  /// means the readings are not a sphere: something else is being measured.
  final double minRadiusMicroTesla;
  final double maxRadiusMicroTesla;

  /// How far the readings may sit from the fitted sphere, relative to its
  /// radius, before the fit is refused: a soft-iron distortion, or a phone
  /// that was not turned far enough.
  final double maxRelativeResidual;

  /// How many readings to keep. Old readings are dropped, so a calibration
  /// follows the phone's current surroundings rather than its whole history.
  final int maxPoints;

  final _points = <List<double>>[];

  int get sampleCount => _points.length;

  void add(CompassSample sample) {
    _points.add([sample.mx, sample.my, sample.mz]);
    if (_points.length > maxPoints) _points.removeAt(0);
  }

  void reset() => _points.clear();

  List<double> _spreads() {
    final min = [double.infinity, double.infinity, double.infinity];
    final max = [
      double.negativeInfinity,
      double.negativeInfinity,
      double.negativeInfinity,
    ];
    for (final p in _points) {
      for (var i = 0; i < 3; i++) {
        if (p[i] < min[i]) min[i] = p[i];
        if (p[i] > max[i]) max[i] = p[i];
      }
    }
    return [for (var i = 0; i < 3; i++) max[i] - min[i]];
  }

  /// The fitted sphere centre, or null while it cannot be trusted.
  List<double>? get _centre {
    if (_points.length < minSamples) return null;
    if (_spreads().any((s) => s < minAxisSpreadMicroTesla)) return null;

    // Algebraic sphere fit: |p|² = 2c·p + (r² − |c|²), linear in c and the
    // constant, so four unknowns and one equation per reading.
    final ata = List.generate(4, (_) => List<double>.filled(4, 0));
    final atb = List<double>.filled(4, 0);
    for (final p in _points) {
      final row = [2 * p[0], 2 * p[1], 2 * p[2], 1.0];
      final b = p[0] * p[0] + p[1] * p[1] + p[2] * p[2];
      for (var i = 0; i < 4; i++) {
        atb[i] += row[i] * b;
        for (var j = 0; j < 4; j++) {
          ata[i][j] += row[i] * row[j];
        }
      }
    }
    final solution = _solve(ata, atb);
    if (solution == null) return null;
    final centre = solution.sublist(0, 3);
    final k = solution[3];
    final radiusSquared =
        k +
        centre[0] * centre[0] +
        centre[1] * centre[1] +
        centre[2] * centre[2];
    if (radiusSquared <= 0) return null;
    final radius = math.sqrt(radiusSquared);
    if (radius < minRadiusMicroTesla || radius > maxRadiusMicroTesla) {
      return null;
    }

    var residual = 0.0;
    for (final p in _points) {
      final d = math.sqrt(
        (p[0] - centre[0]) * (p[0] - centre[0]) +
            (p[1] - centre[1]) * (p[1] - centre[1]) +
            (p[2] - centre[2]) * (p[2] - centre[2]),
      );
      residual += (d - radius).abs();
    }
    residual /= _points.length * radius;
    if (residual > maxRelativeResidual) return null;
    return centre;
  }

  /// True once the phone has been turned enough for the offset to mean
  /// something.
  bool get isComplete => _centre != null;

  /// The offset to subtract from (mx, my, mz), or zero while the calibration
  /// is not complete.
  ({double x, double y, double z}) get offset {
    final centre = _centre;
    if (centre == null) return (x: 0.0, y: 0.0, z: 0.0);
    return (x: centre[0], y: centre[1], z: centre[2]);
  }

  /// The sample with the estimated offset removed. A no-op until the
  /// calibration is complete.
  CompassSample apply(CompassSample sample) {
    final o = offset;
    if (o.x == 0 && o.y == 0 && o.z == 0) return sample;
    return sample.withoutMagOffset(o.x, o.y, o.z);
  }
}

/// Solves a small dense linear system by Gaussian elimination with partial
/// pivoting. Null when the system is singular, which is what a phone that
/// was never turned produces.
List<double>? _solve(List<List<double>> a, List<double> b) {
  const n = 4;
  final m = [
    for (var i = 0; i < n; i++) [...a[i], b[i]],
  ];
  final scale = m
      .expand((row) => row.take(n))
      .fold<double>(0, (acc, v) => math.max(acc, v.abs()));
  if (scale == 0) return null;
  final epsilon = scale * 1e-9;

  for (var col = 0; col < n; col++) {
    var pivot = col;
    for (var row = col + 1; row < n; row++) {
      if (m[row][col].abs() > m[pivot][col].abs()) pivot = row;
    }
    if (m[pivot][col].abs() < epsilon) return null;
    final tmp = m[col];
    m[col] = m[pivot];
    m[pivot] = tmp;
    for (var row = col + 1; row < n; row++) {
      final factor = m[row][col] / m[col][col];
      for (var c = col; c <= n; c++) {
        m[row][c] -= factor * m[col][c];
      }
    }
  }
  final x = List<double>.filled(n, 0);
  for (var row = n - 1; row >= 0; row--) {
    var sum = m[row][n];
    for (var c = row + 1; c < n; c++) {
      sum -= m[row][c] * x[c];
    }
    x[row] = sum / m[row][row];
  }
  return x;
}
