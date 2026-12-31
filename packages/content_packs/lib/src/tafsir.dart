/// Reading tafsir by the ayah, from the copy the APK ships and from the
/// packs the reader downloaded.
///
/// Both are the same SQLite schema, so this file does not care where a text
/// came from: it opens the databases it is given, reads their `edition`
/// rows, and answers `(sura, aya)` lookups from whichever edition was
/// asked for. Adding a fourth tafsir is a pack with that schema and a
/// catalog entry — no code here changes.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:sqlite3/sqlite3.dart';

/// One tafsir a reader can choose.
final class TafsirEdition {
  const TafsirEdition({
    required this.id,
    required this.nameAr,
    this.authorAr = '',
    this.source = '',
    this.licence = '',
    this.packId,
  });

  final String id;
  final String nameAr;
  final String authorAr;

  /// Where the text came from, for the credit line.
  final String source;

  /// The text's own terms, for the credit line.
  final String licence;

  /// Null for the copy inside the app; the pack id otherwise.
  final String? packId;

  /// Whether this text is inside the APK.
  bool get isBundled => packId == null;
}

/// The tafsir texts on the device.
final class TafsirLibrary {
  TafsirLibrary._(this._bundled);

  final Database? _bundled;
  final Map<String, Database> _packs = <String, Database>{};
  final Map<String, _OpenEdition> _editions = <String, _OpenEdition>{};
  final List<TafsirEdition> _order = <TafsirEdition>[];

  /// The editions available now, bundled first, then packs in the order the
  /// catalog listed them.
  List<TafsirEdition> get editions => List<TafsirEdition>.unmodifiable(_order);

  bool get isEmpty => _order.isEmpty;

  TafsirEdition? edition(String id) {
    for (final edition in _order) {
      if (edition.id == id) return edition;
    }
    return null;
  }

  /// The tafsir of one ayah, or null when this edition has no row for it.
  ///
  /// A missing row is not an error: an edition can cover a range, and a
  /// reader is better served by "مفيش تفسير للآية دي" than by a fault.
  String? textFor({
    required String editionId,
    required int sura,
    required int aya,
  }) {
    final open = _editions[editionId];
    if (open == null) return null;
    final rows = open.db.select(
      'select text from tafsir where edition_id = ? and sura = ? and aya = ?'
      ' limit 1',
      <Object?>[open.rowId, sura, aya],
    );
    if (rows.isEmpty) return null;
    final text = rows.first['text'];
    if (text is! String) return null;
    final trimmed = text.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// The run of ayat this text covers, when the edition repeats one text
  /// across a group of ayat.
  ///
  /// Saadi and Ibn Kathir explain a group of ayat together and the source
  /// carries that group's text on every ayah in it. Showing «تفسير الآية ٣»
  /// over a text that is really about 1–7 would be a small lie, so the
  /// sheet can say which ayat the text covers. Returns null when the text
  /// is this ayah's alone, and when the edition has nothing for it.
  ({int from, int to})? coveredAyat({
    required String editionId,
    required int sura,
    required int aya,
  }) {
    final open = _editions[editionId];
    if (open == null) return null;
    final rows = open.db.select(
      'select aya from tafsir where edition_id = ? and sura = ? and text = ('
      'select text from tafsir where edition_id = ? and sura = ? and aya = ?)'
      ' order by aya',
      <Object?>[open.rowId, sura, open.rowId, sura, aya],
    );
    if (rows.isEmpty) return null;
    final ayat = <int>[
      for (final row in rows)
        if (row['aya'] case final int value) value,
    ];
    if (ayat.length <= 1) return null;
    // The contiguous run around this ayah: a text that happens to repeat
    // further down the sura is a different group, not this one.
    var from = aya;
    var to = aya;
    final set = ayat.toSet();
    while (set.contains(from - 1)) {
      from--;
    }
    while (set.contains(to + 1)) {
      to++;
    }
    if (from == to) return null;
    return (from: from, to: to);
  }

  /// Opens a pack's database and adds its editions. Called after an install,
  /// and for every pack already on the device at start-up.
  ///
  /// A file that will not open is skipped, not fatal: one bad pack must not
  /// cost the reader the tafsir that came with the app.
  void addPack({
    required String packId,
    required String path,
    String? editionId,
    String nameAr = '',
  }) {
    removePack(packId);
    final Database db;
    try {
      db = sqlite3.open(path, mode: OpenMode.readOnly);
    } on Object {
      return;
    }
    _packs[packId] = db;
    final found = _readEditions(db, packId: packId);
    if (found.isEmpty && editionId != null && nameAr.isNotEmpty) {
      // A pack whose database has no edition row still says in the catalog
      // which edition it is: trust the catalog rather than hide the text.
      _register(
        TafsirEdition(id: editionId, nameAr: nameAr, packId: packId),
        db,
        editionId,
      );
      return;
    }
    for (final edition in found) {
      _register(edition, db, edition.id);
    }
  }

  /// Closes and forgets a pack. The reader stops seeing its text at once:
  /// the file is gone from the device by the time this is called.
  void removePack(String packId) {
    final db = _packs.remove(packId);
    _order.removeWhere((edition) => edition.packId == packId);
    _editions.removeWhere((_, open) => open.packId == packId);
    try {
      db?.dispose();
    } on Object {
      // Already closed.
    }
  }

  void dispose() {
    for (final db in _packs.values) {
      try {
        db.dispose();
      } on Object {
        // Already closed.
      }
    }
    _packs.clear();
    _editions.clear();
    _order.clear();
    try {
      _bundled?.dispose();
    } on Object {
      // Already closed.
    }
  }

  void _register(TafsirEdition edition, Database db, String rowId) {
    if (_editions.containsKey(edition.id)) return;
    _editions[edition.id] = _OpenEdition(
      db: db,
      rowId: rowId,
      packId: edition.packId,
    );
    _order.add(edition);
  }

  static List<TafsirEdition> _readEditions(Database db, {String? packId}) {
    try {
      final rows = db.select(
        'select id, name_ar, author_ar, source, licence from edition'
        ' order by sort_order, id',
      );
      return <TafsirEdition>[
        for (final row in rows)
          if (row['id'] case final String id)
            TafsirEdition(
              id: id,
              nameAr: row['name_ar'] is String ? row['name_ar'] as String : id,
              authorAr: row['author_ar'] is String
                  ? row['author_ar'] as String
                  : '',
              source: row['source'] is String ? row['source'] as String : '',
              licence: row['licence'] is String ? row['licence'] as String : '',
              packId: packId,
            ),
      ];
    } on Object {
      return const <TafsirEdition>[];
    }
  }

  /// Opens the tafsir the APK ships.
  ///
  /// The asset is gzipped, and SQLite needs a real file, so the first run
  /// unpacks it into the app's support directory and every run after that
  /// opens the file directly. A copy whose size or digest is not the one
  /// this build shipped is replaced rather than trusted: a truncated copy
  /// would answer from a shorter tafsir without saying so.
  ///
  /// Returns null when the build carries no tafsir asset, which is a normal
  /// state, not a fault: the section then offers only what the reader
  /// downloads.
  static Future<TafsirLibrary?> openBundled({
    required Future<ByteData> Function(String path) loadAsset,
    required Future<Directory> Function() supportDirectory,
    required String assetPath,
    required String fileName,
    required String assetSha256,
    int? databaseBytes,
  }) async {
    final ByteData data;
    try {
      data = await loadAsset(assetPath);
    } on Object {
      return null;
    }
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    if (sha256.convert(bytes).toString() != assetSha256) return null;

    final Directory directory;
    try {
      directory = await supportDirectory();
    } on Object {
      return null;
    }
    final file = File('${directory.path}/$fileName');
    try {
      final usable =
          file.existsSync() &&
          (databaseBytes == null || file.lengthSync() == databaseBytes);
      if (!usable) {
        await directory.create(recursive: true);
        final unpacked = gzip.decode(bytes);
        await file.writeAsBytes(unpacked, flush: true);
      }
    } on Object {
      return null;
    }

    final Database db;
    try {
      db = sqlite3.open(file.path, mode: OpenMode.readOnly);
    } on Object {
      return null;
    }
    final library = TafsirLibrary._(db);
    for (final edition in _readEditions(db)) {
      library._register(edition, db, edition.id);
    }
    return library;
  }

  /// Opens databases that are already on the device. Used by tests, and by
  /// any caller that owns the files itself.
  static TafsirLibrary fromDatabases(Iterable<Database> databases) {
    final library = TafsirLibrary._(null);
    for (final db in databases) {
      for (final edition in _readEditions(db)) {
        library._register(edition, db, edition.id);
      }
    }
    return library;
  }
}

final class _OpenEdition {
  const _OpenEdition({required this.db, required this.rowId, this.packId});

  final Database db;

  /// The edition id inside that database.
  final String rowId;

  final String? packId;
}
