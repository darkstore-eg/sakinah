/// SAKINA adhan notifications.
///
/// The schedule is computed on the device from `sakina_prayer_logic` and
/// handed to the platform as local notifications. Nothing here needs the
/// network: no push service, no remote config, no audio download.
library sakina_adhan;

export 'src/adhkar_reminder.dart';
export 'src/controller.dart';
export 'src/downloads.dart';
export 'src/flutter_gateway.dart';
export 'src/gateway.dart';
export 'src/importer.dart';
export 'src/plan.dart';
export 'src/preferences.dart';
export 'src/recorder.dart';
export 'src/reminder_controller.dart';
export 'src/reminder_scheduler.dart';
export 'src/scheduler.dart';
export 'src/store.dart';
