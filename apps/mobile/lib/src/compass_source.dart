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
final class SensorCompassSource implements CompassSource {
  SensorCompassSource({this.staleAfter = const Duration(seconds: 1)});

  final Duration staleAfter;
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
      accelerometerEventStream().listen(
        (event) {
          _accel = event;
          _accelAt = DateTime.now();
        },
        onError: (Object error) => _controller.addError(error),
        cancelOnError: false,
      ),
    );
    _subs.add(
      magnetometerEventStream().listen(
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
