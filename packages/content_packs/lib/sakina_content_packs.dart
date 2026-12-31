/// SAKINA content packs.
///
/// The app ships small. Books and tafsirs arrive as packs from one catalog
/// on the CDN, are checked against the size and sha256 the catalog names,
/// unpack into their own directory, and are recorded in a registry on the
/// device. Removing a pack removes its files, and everything that reads
/// packs — the library screen, the books search, the tafsir sheet — reads
/// the registry, so a removed pack stops answering at once.
///
/// The tafsir the APK ships uses the same SQLite schema as a tafsir pack,
/// so adding a fourth tafsir is a catalog entry and a file, never a code
/// change.
library;

export 'src/library_screen.dart';
export 'src/pack_catalog.dart';
export 'src/pack_downloader.dart';
export 'src/pack_http.dart';
export 'src/pack_manager.dart';
export 'src/pack_problem.dart';
export 'src/pack_store.dart';
export 'src/tafsir.dart';
export 'src/tafsir_sheet.dart';
