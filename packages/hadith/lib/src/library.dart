import 'package:crypto/crypto.dart';

import 'dart:convert';

import 'bundle.dart';
import 'problem.dart';
import 'dataset.dart';
import 'index.dart';

/// Reads one asset as text, or null when it is not there.
typedef AssetTextLoader = Future<String?> Function(String path);

/// Thrown when the build carries no dataset at all.
///
/// That is a normal state, not a fault: the section is built and the data
/// arrives as its own bundled dataset. The UI shows an empty state for it,
/// never an error.
final class HadithLibraryAbsent implements Exception {
  const HadithLibraryAbsent();

  @override
  String toString() => 'مفيش بيانات أحاديث مرفقة في النسخة دي';
}

/// The bundled library: a manifest, and one book's hadiths in memory at a
/// time.
///
/// The full set is 35,982 hadiths across seven collections. Parsing all of
/// that at once costs hundreds of megabytes, so a book is loaded when the
/// reader opens it and the previous book is dropped. Opening another book
/// replaces the resident one; nothing loads in the background.
final class BundledHadithLibrary {
  BundledHadithLibrary({
    required this.load,
    this.assetRoot = 'packages/sakina_hadith/assets/hadith',
  });

  final AssetTextLoader load;
  final String assetRoot;

  HadithIndex? _index;
  HadithDataset? _open;
  String? _openBookId;

  HadithIndex? get index => _index;

  /// The book currently in memory, if any.
  HadithDataset? get openDataset => _open;

  String? get openBookId => _openBookId;

  Future<HadithIndex> loadIndex() async {
    final raw = await load('$assetRoot/manifest.json');
    if (raw == null) throw const HadithLibraryAbsent();
    final index = HadithIndex.fromJson(jsonDecode(raw) as Map<String, Object?>);
    final problems = index.validate();
    if (problems.isNotEmpty) {
      throw HadithDatasetException(problems);
    }
    _index = index;
    return index;
  }

  /// Loads one book, replacing whatever was open.
  Future<HadithDataset> openBook(String bookId) async {
    final index = _index;
    if (index == null) {
      throw const FormatException('الفهرس لسه ما اتحمّلش');
    }
    if (_openBookId == bookId && _open != null) return _open!;
    final entry = _bookEntry(index, bookId);
    if (entry == null) {
      throw FormatException('كتاب غير معروف في الفهرس: $bookId');
    }
    final raw = await load('$assetRoot/books/$bookId.json');
    if (raw == null) {
      throw FormatException('ملف الكتاب مش موجود: $bookId');
    }
    // The manifest carries the hash of what was generated; a mismatch means
    // the file on disk is not the file that was checked, so it is refused
    // rather than shown.
    final digest = sha256.convert(utf8.encode(raw)).toString();
    final expected = entry.sha256;
    if (expected != null && digest != expected) {
      throw HadithDatasetException([
        HadithProblem(
          'book_hash_mismatch',
          'بصمة ملف الكتاب «$bookId» مش مطابقة للفهرس: الملف اتغيّر بعد التوليد.',
        ),
      ]);
    }
    final dataset = HadithDataset.fromBundle(HadithBundle.fromJsonString(raw));
    _open = dataset;
    _openBookId = bookId;
    return dataset;
  }

  /// Drops the resident book.
  void close() {
    _open = null;
    _openBookId = null;
  }

  static HadithBookEntry? _bookEntry(HadithIndex index, String bookId) {
    for (final collection in index.collections) {
      for (final book in collection.books) {
        if (book.id == bookId) return book;
      }
    }
    return null;
  }
}
