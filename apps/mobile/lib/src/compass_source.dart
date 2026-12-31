import 'dart:async';

import 'package:sakina_qibla_compass/qibla_compass.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Where raw compass samples come from. The app owns the sensor plugin;
/// the math lives in sakina_qibla_compass.
abstract interface class CompassSource {
  Stream<CompassSample> get samples;
  void dispose();
}

/// Magnetometer + accelerometer from `sensors_plus`, paired into one
/// sample. The accelerometer is what makes the heading tilt compensated,
/// so a sample is only emitted when both readings are recent.
///
/// The accelerometer is read faster than the magnetometer on purpose: the
/// tilt is what has to be fresh. Pairing the two at the same rate leaves the
/// tilt up to one magnetometer period old, and while the phone is being
/// turned that stale tilt is exactly what bends the heading.
final class SensorCompassSource implements CompassSource {
  SensorCompassSource({
    this.staleAfter = const Duration(milliseconds: 400),
    this.accelerometerInterval = SensorInterval.uiInterval,
    this.magnetometerInterval = SensorInterval.uiInterval,
  });

  /// How old the accelerometer reading may be before a magnetometer reading
  /// is dropped instead of paired with a tilt that no longer holds.
  final Duration staleAfter;

  final Duration accelerometerInterval;

  /// Both sensors are asked for the same ~66 ms period. The magnetometer used
  /// to be asked at [SensorInterval.normalInterval] (200 ms), which is a
  /// fifth of a second between the readings the needle is drawn from: no
  /// amount of smoothing makes that feel attached to the phone. The phone may
  /// deliver slower than asked; the filter weights by real time, so a slower
  /// device stays stable rather than lurching.
  final Duration magnetometerInterval;
  final _controller = StreamController<CompassSample>.broadcast();
  final _subs = <StreamSubscription<dynamic>>[];
  AccelerometerEvent? _accel;
  DateTime? _accelAt;
  bool _started = false;

  @override
  Stream<CompassSample> get samples {
    _start();
    return _controller.stream;
  }

  void _start() {
    if (_started) return;
    _started = true;
    _subs.add(
      accelerometerEventStream(samplingPeriod: accelerometerInterval).listen(
        (event) {
          _accel = event;
          _accelAt = DateTime.now();
        },
        onError: (Object error) => _controller.addError(error),
        cancelOnError: false,
      ),
    );
    _subs.add(
      magnetometerEventStream(samplingPeriod: magnetometerInterval).listen(
        (event) {
          final accel = _accel;
          final at = _accelAt;
          if (accel == null || at == null) return;
          if (DateTime.now().difference(at) > staleAfter) return;
          _controller.add(
            CompassSample(
              ax: accel.x,
              ay: accel.y,
              az: accel.z,
              mx: event.x,
              my: event.y,
              mz: event.z,
            ),
          );
        },
        onError: (Object error) => _controller.addError(error),
        cancelOnError: false,
      ),
    );
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
    _controller.close();
  }
}
