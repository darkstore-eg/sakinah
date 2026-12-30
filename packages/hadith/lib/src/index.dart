import 'dataset_version.dart';
import 'json_reader.dart';
import 'licence.dart';
import 'problem.dart';

/// One book inside the bundled library: everything the UI needs to list it
/// without loading its hadith text.
final class HadithBookEntry {
  const HadithBookEntry({
    required this.id,
    required this.section,
    required this.name,
    required this.first,
    required this.last,
    required this.hadiths,
    required this.graded,
    required this.bytes,
    this.sha256,
  });

  final String id;
  final int section;

  /// The source's own section title. Null when the source gives none; the
  /// section does not invent a title.
  final String? name;

  /// The hadith-number range this book covers, used to find the book that
  /// holds a saved hadith without loading anything.
  final int first;
  final int last;

  final int hadiths;
  final int graded;
  final int bytes;

  /// The book file's hash, when the build ships one file per book. A build
  /// that ships one file per collection leaves this null and the collection's
  /// own hash is the check.
  final String? sha256;

  bool covers(int number) => number >= first && number <= last;
}

/// One collection (صحيح البخاري …) with its books.
final class HadithCollectionEntry {
  const HadithCollectionEntry({
    required this.id,
    required this.nameAr,
    required this.nameSource,
    required this.hadiths,
    required this.graded,
    required this.books,
    this.file,
    this.bytes,
    this.sha256,
  });

  final String id;

  /// The collection's Arabic name: a display label for a known collection,
  /// not a field of the source data.
  final String nameAr;

  /// The collection name the dataset itself uses.
  final String? nameSource;

  final int hadiths;
  final int graded;
  final List<HadithBookEntry> books;

  /// The file this collection is downloaded from, when the dataset is served
  /// rather than bundled. Null in a build that carries its books.
  final String? file;

  /// That file's size and hash, checked before any record is read.
  final int? bytes;
  final String? sha256;

  HadithBookEntry? bookForHadith(int number) {
    for (final book in books) {
      if (book.covers(number)) return book;
    }
    return null;
  }
}

/// The manifest of the bundled library: seven collections, their books, and
/// the provenance every one of them carries.
///
/// Nothing here holds hadith text, so the section can show what is available
/// without loading a single hadith.
final class HadithIndex {
  const HadithIndex({
    required this.datasetId,
    required this.datasetVersion,
    required this.generatedAt,
    required this.licences,
    required this.collections,
  });

  static const int currentSchemaVersion = 1;
  static const Set<String> jsonKeys = {
    'schema_version',
    'dataset_id',
    'dataset_version',
    'generated_at',
    'licences',
    'collections',
    // Where the files are served from, and how the dataset is split. Both are
    // provenance for a reader of the manifest; neither is read as data.
    'storage',
    'split',
  };

  final String datasetId;
  final String datasetVersion;
  final DateTime generatedAt;
  final List<DatasetLicence> licences;
  final List<HadithCollectionEntry> collections;

  DatasetVersion get version => DatasetVersion.parse(datasetVersion);

  int get hadiths =>
      collections.fold(0, (total, collection) => total + collection.hadiths);

  int get books => collections.fold(
    0,
    (total, collection) => total + collection.books.length,
  );

  HadithCollectionEntry? collection(String id) {
    for (final entry in collections) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  /// The book that holds a hadith id of the form
  /// `sunnah.com:<collection>:<number>`.
  HadithBookEntry? bookForId(String id) {
    final parts = id.split(':');
    if (parts.length < 3) return null;
    final collection = this.collection(parts[1]);
    if (collection == null) return null;
    final number = int.tryParse(parts[2]);
    if (number == null) return null;
    return collection.bookForHadith(number);
  }

  List<HadithProblem> validate() {
    final problems = <HadithProblem>[];
    if (datasetId.trim().isEmpty) {
      problems.add(
        const HadithProblem('index_id_missing', 'الفهرس بدون معرّف.'),
      );
    }
    if (DatasetVersion.tryParse(datasetVersion) == null) {
      problems.add(
        HadithProblem(
          'index_version_invalid',
          'إصدار الفهرس «$datasetVersion» مش على صيغة major.minor.patch.',
        ),
      );
    }
    if (collections.isEmpty) {
      problems.add(
        const HadithProblem('index_empty', 'الفهرس مفيش فيه مجموعات.'),
      );
    }
    final licensed = licences.map((licence) => licence.sourceName).toSet();
    for (final licence in licences) {
      problems.addAll(licence.validate());
    }
    if (!licensed.contains('sunnah.com')) {
      problems.add(
        const HadithProblem(
          'index_source_unlicensed',
          'مفيش ترخيص للمصدر sunnah.com في الفهرس.',
        ),
      );
    }
    final seen = <String>{};
    for (final collection in collections) {
      for (final book in collection.books) {
        if (!seen.add(book.id)) {
          problems.add(
            HadithProblem('index_book_duplicate', 'كتاب مكرر: ${book.id}.'),
          );
        }
        if (book.hadiths <= 0) {
          problems.add(
            HadithProblem('index_book_empty', 'كتاب بدون أحاديث: ${book.id}.'),
          );
        }
      }
    }
    return problems;
  }

  factory HadithIndex.fromJson(Map<String, Object?> json) {
    rejectUnknownKeys(json, jsonKeys, 'الفهرس');
    final schema = readInt(json, 'schema_version', 'الفهرس');
    if (schema != currentSchemaVersion) {
      throw FormatException('نسخة فهرس غير مدعومة: $schema');
    }
    final licencesJson = readList(json['licences'], 'الفهرس.licences');
    final collectionsJson = readList(json['collections'], 'الفهرس.collections');
    return HadithIndex(
      datasetId: readText(json, 'dataset_id', 'الفهرس'),
      datasetVersion: readText(json, 'dataset_version', 'الفهرس'),
      generatedAt: readDateTime(json, 'generated_at', 'الفهرس'),
      licences: List<DatasetLicence>.unmodifiable([
        for (var i = 0; i < licencesJson.length; i++)
          DatasetLicence.fromJson(
            readObject(licencesJson[i], 'الفهرس.licences[$i]'),
            'الفهرس.licences[$i]',
          ),
      ]),
      collections: List<HadithCollectionEntry>.unmodifiable([
        for (var i = 0; i < collectionsJson.length; i++)
          _collection(readObject(collectionsJson[i], 'الفهرس.collections[$i]')),
      ]),
    );
  }

  static HadithCollectionEntry _collection(Map<String, Object?> json) {
    const keys = {
      'id',
      'name_ar',
      'name_source',
      'hadiths',
      'graded',
      'bytes',
      'books',
      'file',
      'sha256',
    };
    rejectUnknownKeys(json, keys, 'المجموعة');
    final booksJson = readList(json['books'], 'المجموعة.books');
    return HadithCollectionEntry(
      id: readText(json, 'id', 'المجموعة'),
      nameAr: readText(json, 'name_ar', 'المجموعة'),
      nameSource: readOptionalString(json, 'name_source'),
      hadiths: readInt(json, 'hadiths', 'المجموعة'),
      graded: readInt(json, 'graded', 'المجموعة'),
      file: readOptionalString(json, 'file'),
      bytes: readOptionalInt(json, 'bytes'),
      sha256: readOptionalString(json, 'sha256'),
      books: List<HadithBookEntry>.unmodifiable([
        for (var i = 0; i < booksJson.length; i++)
          _book(readObject(booksJson[i], 'المجموعة.books[$i]')),
      ]),
    );
  }

  static HadithBookEntry _book(Map<String, Object?> json) {
    const keys = {
      'id',
      'section',
      'name',
      'first',
      'last',
      'hadiths',
      'graded',
      'bytes',
      'sha256',
    };
    rejectUnknownKeys(json, keys, 'الكتاب');
    return HadithBookEntry(
      id: readText(json, 'id', 'الكتاب'),
      section: readInt(json, 'section', 'الكتاب'),
      name: readOptionalString(json, 'name'),
      first: readInt(json, 'first', 'الكتاب'),
      last: readInt(json, 'last', 'الكتاب'),
      hadiths: readInt(json, 'hadiths', 'الكتاب'),
      graded: readInt(json, 'graded', 'الكتاب'),
      bytes: readInt(json, 'bytes', 'الكتاب'),
      sha256: readOptionalString(json, 'sha256'),
    );
  }
}
