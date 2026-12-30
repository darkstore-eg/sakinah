import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'bundle.dart';
import 'dataset.dart';
import 'index.dart';
import 'library.dart';
import 'problem.dart';
import 'store.dart';

/// Reads bytes from a URL. The app supplies this, so the package itself never
/// touches the network.
typedef BytesFetcher = Future<List<int>> Function(Uri url);

/// Where one collection's downloaded file lives on the device.
typedef CollectionStoreFor = HadithDatasetStore Function(String collectionId);

/// The served library: the same interface as the bundled one, with the
/// records coming from a release instead of from the build.
///
/// The manifest is read first and its hash checked against the one compiled
/// into the app; only then is a collection downloaded, and only that
/// collection's hash decides whether its records are shown. A file that does
/// not match is deleted, retried once, and then reported. Nothing half
/// downloaded is ever parsed: a collection is read from disk only after it was
/// written whole.
final class RemoteHadithLibrary {
  RemoteHadithLibrary({
    required this.fetch,
    required this.storeFor,
    required this.manifestUrl,
    required this.manifestSha256,
    required this.releaseBase,
    this.retries = 1,
  });

  final BytesFetcher fetch;
  final CollectionStoreFor storeFor;

  /// The manifest's address, and the hash it must have. The manifest is the
  /// one document no other hash vouches for, so its hash is pinned here.
  final Uri manifestUrl;
  final String manifestSha256;

  /// Where the collection files live, without a trailing slash.
  final String releaseBase;

  /// How many times a file that failed its hash is fetched again.
  final int retries;

  HadithIndex? _index;
  HadithDataset? _open;
  String? _openBookId;
  final Set<String> _verified = <String>{};

  HadithIndex? get index => _index;

  HadithDataset? get openDataset => _open;

  String? get openBookId => _openBookId;

  /// Downloads the manifest and returns the index. Throws
  /// [HadithLibraryAbsent] when there is no network to reach it with, and
  /// [HadithDatasetException] when it arrives but does not match its hash.
  Future<HadithIndex> loadIndex({bool refresh = false}) async {
    if (_index != null && !refresh) return _index!;
    final List<int> bytes;
    try {
      bytes = await fetch(manifestUrl);
    } on Object {
      throw const HadithLibraryAbsent();
    }
    final digest = sha256.convert(bytes).toString();
    if (digest != manifestSha256) {
      throw HadithDatasetException([
        HadithProblem(
          'manifest_hash_mismatch',
          'بصمة الفهرس مش مطابقة للبصمة المثبّتة في النسخة دي: '
              'المستند اللي وصل مش المستند اللي اتحقق منه.',
        ),
      ]);
    }
    final index = HadithIndex.fromJson(
      jsonDecode(utf8.decode(bytes)) as Map<String, Object?>,
    );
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
    final collection = _collectionOf(index, bookId);
    if (collection == null) {
      throw FormatException('الكتاب مش تابع لمجموعة معروفة: $bookId');
    }
    final document = await _collectionDocument(collection);
    final books = (document['books'] as List<Object?>).cast<Object?>();
    Map<String, Object?>? found;
    for (final book in books) {
      final map = book as Map<String, Object?>;
      if (map['id'] == bookId) {
        found = map;
        break;
      }
    }
    if (found == null) {
      throw FormatException('الكتاب مش موجود في ملف المجموعة: $bookId');
    }
    final bundle = <String, Object?>{
      'schema_version': document['schema_version'],
      'dataset_id': '${document['dataset_id']}:$bookId',
      'dataset_version': document['dataset_version'],
      'generated_at': document['generated_at'],
      'licences': document['licences'],
      'records': found['records'],
      'curated_ids': const <Object?>[],
    };
    final dataset = HadithDataset.fromBundle(
      HadithBundle.fromJsonString(jsonEncode(bundle)),
    );
    _open = dataset;
    _openBookId = bookId;
    return dataset;
  }

  /// Drops the resident book.
  void close() {
    _open = null;
    _openBookId = null;
  }

  /// Deletes every downloaded collection: the licence-ends path.
  Future<void> deleteAll() async {
    final index = _index;
    if (index == null) return;
    for (final collection in index.collections) {
      await storeFor(collection.id).delete();
      _verified.remove(collection.id);
    }
    close();
  }

  Future<Map<String, Object?>> _collectionDocument(
    HadithCollectionEntry collection,
  ) async {
    final store = storeFor(collection.id);
    final cached = await store.read();
    if (cached != null && _verified.contains(collection.id)) {
      return jsonDecode(cached) as Map<String, Object?>;
    }
    if (cached != null) {
      // Written by an earlier run: check it before trusting it.
      if (_matches(cached, collection)) {
        _verified.add(collection.id);
        return jsonDecode(cached) as Map<String, Object?>;
      }
      await store.delete();
    }

    final file = collection.file;
    final expected = collection.sha256;
    if (file == null || expected == null) {
      throw HadithDatasetException([
        HadithProblem(
          'collection_file_missing',
          'المجموعة «${collection.id}» مش محدِّدة ملف ولا بصمة في الفهرس.',
        ),
      ]);
    }

    Object? lastProblem;
    for (var attempt = 0; attempt <= retries; attempt++) {
      try {
        final bytes = await fetch(Uri.parse('$releaseBase/$file'));
        final digest = sha256.convert(bytes).toString();
        if (digest != expected) {
          lastProblem = HadithProblem(
            'collection_hash_mismatch',
            'بصمة ملف «${collection.id}» مش مطابقة للفهرس: '
                'الملف اللي وصل مش الملف اللي اتحقق منه.',
          );
          continue;
        }
        final text = utf8.decode(bytes);
        await store.write(text);
        _verified.add(collection.id);
        return jsonDecode(text) as Map<String, Object?>;
      } on Object catch (error) {
        lastProblem = error;
      }
    }
    throw HadithDatasetException([
      lastProblem is HadithProblem
          ? lastProblem
          : HadithProblem(
              'collection_download_failed',
              'تعذّر تنزيل مجموعة «${collection.id}»: '
                  'اتجرّب ${retries + 1} مرة.',
            ),
    ]);
  }

  bool _matches(String text, HadithCollectionEntry collection) {
    final expected = collection.sha256;
    if (expected == null) return false;
    return sha256.convert(utf8.encode(text)).toString() == expected;
  }

  static HadithCollectionEntry? _collectionOf(
    HadithIndex index,
    String bookId,
  ) {
    for (final collection in index.collections) {
      for (final book in collection.books) {
        if (book.id == bookId) return collection;
      }
    }
    return null;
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
