/// SAKINA's fasting section.
///
/// What today is, which of the coming days are fasted, a personal mark for
/// today, and one local reminder the night before. The Hijri dates come from
/// the app's own calendar (`HijriDate`), and the preferences stay in
/// shared_preferences on the device: no network, no account, no analytics.
library sakina_fasting;

export 'src/day.dart';
export 'src/preferences.dart';
export 'src/reminder.dart';
export 'src/screens.dart';
export 'src/store.dart';
