/// SAKINA adhkar section.
///
/// The text is the Hisn al-Muslim (حصن المسلم) corpus shipped as an
/// asset, with its repeat count and its reference. Everything here runs
/// offline: the corpus is parsed from the bundle once, and the daily
/// counter is a single JSON record in shared_preferences. No network, no
/// audio.
library sakina_adhkar;

export 'src/model.dart';
export 'src/progress.dart';
export 'src/repository.dart';
export 'src/screens.dart';
export 'src/tasbih.dart';
export 'src/tasbih_screen.dart';
