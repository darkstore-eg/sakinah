/// Sakina compass: device heading and the qibla needle angle.
///
/// The sensor plugin lives in the app; this package only turns samples
/// into numbers, so it is testable without a device and works the same on
/// Android, iOS and web.
library;

export 'src/calibration.dart';
export 'src/compass.dart';
export 'src/heading.dart';
export 'src/needle.dart';
export 'src/wmm.dart';
