/// SAKINA's daily heart section.
///
/// Two features share one screen: مرآة القلب, a private check-in on the
/// day's worship, and بوصلة الخير, one good deed suggested for today. Both
/// keep their records in shared_preferences on the device and nowhere
/// else: no network, no account, no analytics, no comparison with anyone.
library sakina_heart;

export 'src/compass.dart';
export 'src/day.dart';
export 'src/mirror.dart';
export 'src/screens.dart';
export 'src/store.dart';
