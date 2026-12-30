import 'bundle.dart';
import 'dataset_version.dart';
import 'hadith.dart';
import 'licence.dart';
import 'problem.dart';
import 'search_index.dart';

/// One chapter of one book, as the dataset lists it.
final class HadithChapter {
  const HadithChapter({
    required this.key,
    required this.chapterName,
    required this.hadiths,
  });

  /// Stable key: the chapter name, or the empty string for records whose
  /// source gives no chapter.
  final String key;

  /// Null when the source gives no chapter for these records. The section
  /// says so; it does not invent a chapter name.
  final String? chapterName;

  final List<Hadith> hadiths;
}

/// One book, with its chapters in the order the dataset lists them.
final class HadithBook {
  const HadithBook({
    required this.key,
    required this.bookName,
    required this.sourceName,
    required this.chapters,
  });

  final String key;
  final String bookName;
  final String sourceName;
  final List<HadithChapter> chapters;

  int get count =>
      chapters.fold(0, (total, chapter) => total + chapter.hadiths.length);

  List<Hadith> get hadiths => [
    for (final chapter in chapters) ...chapter.hadiths,
  ];
}

/// A record the section refuses to show, and why.
final class WithheldRecord {
  const WithheldRecord({required this.recordId, required this.problems});

  final String recordId;
  final List<HadithProblem> problems;
}

/// A loaded dataset, ready to browse and search.
///
/// Records with any problem are withheld: they are never listed, never
/// searchable and never shareable. Dataset-scoped problems (schema, duplicate
/// ids, an unlicensed source) reject the whole dataset instead, because
/// those mean the file itself cannot be trusted.
final class HadithDataset {
  HadithDataset._({
    required this.datasetId,
    required this.version,
    required this.generatedAt,
    required this.licences,
    required this.hadiths,
    required this.withheld,
    required this.books,
    required this.curatedIds,
  }) : _search = HadithSearchIndex(hadiths),
       _byId = {for (final hadith in hadiths) hadith.id: hadith};

  final String datasetId;
  final DatasetVersion version;
  final DateTime generatedAt;
  final List<DatasetLicence> licences;

  /// Displayable records, in dataset order.
  final List<Hadith> hadiths;

  final List<WithheldRecord> withheld;
  final List<HadithBook> books;
  final List<String> curatedIds;

  final HadithSearchIndex _search;
  final Map<String, Hadith> _byId;

  bool get isEmpty => hadiths.isEmpty;

  factory HadithDataset.fromBundle(HadithBundle bundle) {
    final problems = bundle.validate();
    final datasetProblems = problems
        .where((problem) => problem.isDatasetScoped)
        .toList();
    if (datasetProblems.isNotEmpty) {
      throw HadithDatasetException(datasetProblems);
    }
    final withheld = <WithheldRecord>[];
    final displayable = <Hadith>[];
    for (final record in bundle.records) {
      final recordProblems = problems
          .where((problem) => problem.recordId == record.id)
          .toList();
      if (recordProblems.isEmpty) {
        displayable.add(record);
      } else {
        withheld.add(
          WithheldRecord(recordId: record.id, problems: recordProblems),
        );
      }
    }
    final curated = [
      for (final id in bundle.curatedIds)
        if (displayable.any((hadith) => hadith.id == id)) id,
    ];
    return HadithDataset._(
      datasetId: bundle.datasetId,
      version: bundle.version,
      generatedAt: bundle.generatedAt,
      licences: bundle.licences,
      hadiths: List<Hadith>.unmodifiable(displayable),
      withheld: List<WithheldRecord>.unmodifiable(withheld),
      books: List<HadithBook>.unmodifiable(_buildBooks(displayable)),
      curatedIds: List<String>.unmodifiable(curated),
    );
  }

  /// Books in first-appearance order, chapters inside each book in
  /// first-appearance order. Source order is preserved: sorting these
  /// alphabetically would reorder the source.
  static List<HadithBook> _buildBooks(List<Hadith> records) {
    final bookOrder = <String>[];
    final bookSource = <String, String>{};
    final chapterOrder = <String, List<String>>{};
    final chapterRecords = <String, Map<String, List<Hadith>>>{};
    final chapterName = <String, String?>{};

    for (final record in records) {
      final bookKey = '${record.sourceName}|${record.bookName}';
      if (!bookSource.containsKey(bookKey)) {
        bookSource[bookKey] = record.sourceName;
        bookOrder.add(bookKey);
        chapterOrder[bookKey] = <String>[];
        chapterRecords[bookKey] = <String, List<Hadith>>{};
      }
      final chapterKey = record.chapterName ?? '';
      final order = chapterOrder[bookKey]!;
      final records2 = chapterRecords[bookKey]!;
      if (!records2.containsKey(chapterKey)) {
        order.add(chapterKey);
        records2[chapterKey] = <Hadith>[];
        chapterName['$bookKey|$chapterKey'] = record.chapterName;
      }
      records2[chapterKey]!.add(record);
    }

    return [
      for (final bookKey in bookOrder)
        HadithBook(
          key: bookKey,
          bookName: records
              .firstWhere(
                (record) =>
                    '${record.sourceName}|${record.bookName}' == bookKey,
              )
              .bookName,
          sourceName: bookSource[bookKey]!,
          chapters: [
            for (final chapterKey in chapterOrder[bookKey]!)
              HadithChapter(
                key: chapterKey,
                chapterName: chapterName['$bookKey|$chapterKey'],
                hadiths: List<Hadith>.unmodifiable(
                  chapterRecords[bookKey]![chapterKey]!,
                ),
              ),
          ],
        ),
    ];
  }

  Hadith? byId(String id) => _byId[id];

  /// The curated selection, in the order the dataset lists it.
  List<Hadith> curated() => [
    for (final id in curatedIds)
      if (_byId[id] != null) _byId[id]!,
  ];

  List<Hadith> search(String query) => _search.search(query);

  HadithBook? bookByKey(String key) {
    for (final book in books) {
      if (book.key == key) return book;
    }
    return null;
  }
}
