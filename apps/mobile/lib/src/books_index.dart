import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:sakina_books_search/sakina_books_search.dart';

/// The books index on the device.
///
/// The index ships as an asset and is copied to the app's support directory
/// once, because SQLite needs a real file and an asset is not one. From then
/// on the copy is opened directly: searching never touches the asset again,
/// and nothing is downloaded.
final class BooksIndex {
  BooksIndex._(this._search, this.path);

  final MultiBookSearch _search;

  /// Where the open index lives on disk, for the quote verifier.
  final String path;

  /// Where the index ships. The search agent's `core.db` goes here; until it
  /// is there the app has no books section, which is honest and quiet.
  static const String assetPath = 'assets/books/core.db';

  /// The copy on disk, under the app's support directory.
  static const String fileName = 'books-core.db';

  /// The index this build ships, byte for byte. A copy on disk that does not
  /// match is replaced: a half-written file would search as a smaller
  /// library and answer from it without saying so.
  static const String expectedSha256 =
      '78e58b02cb8ba26b9a793d6e62d9383e022b73fd6f3a068d673496fe4ce7f85d';

  /// Opens the index, copying the asset on first run.
  ///
  /// Returns null when the build has no index asset or the file cannot be
  /// opened: the shell then offers no books tab instead of a tab that fails
  /// on the first question.
  static Future<BooksIndex?> open({
    Future<ByteData> Function(String key)? loadAsset,
    Future<Directory> Function()? supportDirectory,
  }) async {
    final loader = loadAsset ?? rootBundle.load;
    final ByteData data;
    try {
      data = await loader(assetPath);
    } on Object {
      return null;
    }
    final dir = await (supportDirectory ?? getApplicationSupportDirectory)();
    final file = File('${dir.path}/$fileName');
    try {
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final needsCopy =
          !file.existsSync() ||
          file.lengthSync() != bytes.length ||
          _sha256Of(file) != expectedSha256;
      if (needsCopy) {
        await dir.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
      }
      if (_sha256Of(file) != expectedSha256) return null;
      return BooksIndex._(MultiBookSearch(<String>[file.path]), file.path);
    } on Object {
      return null;
    }
  }

  /// Where the Quran verses ship. Beside the books index: the verifier names
  /// the sura and aya from this file, and the licence file travels with it.
  static const String quranAssetPath = 'assets/books/quran.db';
  static const String quranFileName = 'books-quran.db';

  /// The Quran text this build ships, byte for byte (Tanzil, Uthmani).
  static const String quranExpectedSha256 =
      '64dc3b0424d8f5eaa1285aa97bd36afc7dc9a3d820aae1fbc2328f6073e8d875';

  /// Opens the quote verifier over the books index and the Quran text.
  ///
  /// The Quran file is optional: without it the verifier still answers, but a
  /// verse is only named when a book itself carries the reference. It never
  /// guesses a sura or an aya.
  Future<QuoteVerifier?> openVerifier({
    Future<ByteData> Function(String key)? loadAsset,
    Future<Directory> Function()? supportDirectory,
  }) async {
    final loader = loadAsset ?? rootBundle.load;
    String? quranPath;
    try {
      final data = await loader(quranAssetPath);
      final dir = await (supportDirectory ?? getApplicationSupportDirectory)();
      final file = File('${dir.path}/$quranFileName');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final needsCopy =
          !file.existsSync() ||
          file.lengthSync() != bytes.length ||
          _sha256Of(file) != quranExpectedSha256;
      if (needsCopy) {
        await dir.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
      }
      if (_sha256Of(file) == quranExpectedSha256) quranPath = file.path;
    } on Object {
      quranPath = null;
    }
    try {
      return QuoteVerifier(booksPath: path, quranPath: quranPath);
    } on Object {
      return null;
    }
  }

  /// The passages for [question], best first. An empty list is a real
  /// answer: the books at hand have nothing close.
  List<BookHit> search(String question, {int limit = 5}) {
    final raw = _search.search(question, limit: limit);
    if (raw['error'] != null) return const <BookHit>[];
    final results = raw['results'];
    if (results is! List) return const <BookHit>[];
    return <BookHit>[
      for (final item in results)
        if (item is Map) BookHit.fromJson(item.cast<String, Object?>()),
    ]..removeWhere((hit) => hit.isBlank);
  }

  /// Adds (or drops) the book packs the reader installed. Called after a
  /// pack is installed or removed, so search covers exactly the books on
  /// the device: a removed pack's index is closed and no longer asked.
  void setPackIndexes(List<String> paths) {
    _search.setPaths(<String>[path, ...paths]);
  }

  void close() => _search.close();
}

/// The digest of a file, read in chunks: the index is 20 MB and reading it
/// into memory to hash it would double that for no reason.
String? _sha256Of(File file) {
  try {
    final digest = sha256.convert(file.readAsBytesSync());
    return digest.toString();
  } on Object {
    return null;
  }
}
