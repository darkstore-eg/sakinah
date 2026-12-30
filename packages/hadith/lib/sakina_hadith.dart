/// SAKINA hadith section.
///
/// The data model and the rules that keep the section honest (verbatim text,
/// attributed rulings, verification states, source links, licence and
/// deletion), plus the section UI. No network, no API keys, no database
/// dump: a dataset arrives as one versioned document and is replaced or
/// deleted whole.
///
/// No hadith text is bundled in this build. The only records in the tree are
/// synthetic test fixtures under `test/`, which never ship.
library;

export 'src/arabic_text.dart';
export 'src/bundle.dart';
export 'src/dataset.dart';
export 'src/dataset_version.dart';
export 'src/hadith.dart';
export 'src/hadith_detail_screen.dart';
export 'src/hadith_ruling.dart';
export 'src/index.dart';
export 'src/installer.dart';
export 'src/library.dart';
export 'src/licence.dart';
export 'src/hadith_section.dart';
export 'src/loader.dart';
export 'src/problem.dart';
export 'src/remote.dart';
export 'src/search_index.dart';
export 'src/share_text.dart';
export 'src/store.dart';
export 'src/verification.dart';
export 'src/widgets.dart';
