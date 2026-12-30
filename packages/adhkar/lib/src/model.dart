/// Immutable model for the adhkar corpus that ships in
/// `assets/adhkar_hisn_almuslim.json`.
///
/// The JSON is generated from a pinned, checksummed copy of the book text
/// (see `docs/ADHKAR_AND_ADHAN.md`); this file never invents or edits a
/// dhikr. Parsing is strict: a missing or empty field is a
/// [FormatException], not a silent default, because an adhkar screen that
/// renders the wrong text is worse than one that refuses to open.
library;

/// One dhikr: its Arabic text, how many times it is said, and where it
/// comes from.
final class Dhikr {
  const Dhikr({
    required this.id,
    required this.text,
    required this.count,
    required this.reference,
  });

  /// Stable id (`category-position`), used as the counter's key.
  final String id;
  final String text;

  /// Repetitions the book gives for this dhikr (always >= 1).
  final int count;

  /// The book's own reference (hadith source), never empty.
  final String reference;

  factory Dhikr.fromJson(Map<String, Object?> json) {
    final id = _string(json, 'id');
    final text = _string(json, 'text');
    final reference = _string(json, 'reference');
    final rawCount = json['count'];
    if (rawCount is! int || rawCount < 1) {
      throw FormatException('dhikr $id has no usable repeat count: $rawCount');
    }
    return Dhikr(
      id: id,
      text: text,
      count: rawCount,
      reference: reference,
    );
  }

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('dhikr field "$key" is missing or empty');
    }
    return value.trim();
  }
}

/// One chapter of the book (أذكار الصباح والمساء, أذكار النوم, ...).
final class AdhkarCategory {
  const AdhkarCategory({
    required this.id,
    required this.title,
    required this.items,
  });

  final String id;
  final String title;
  final List<Dhikr> items;

  factory AdhkarCategory.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final title = json['title'];
    final items = json['items'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('category without an id');
    }
    if (title is! String || title.trim().isEmpty) {
      throw FormatException('category $id has no title');
    }
    if (items is! List || items.isEmpty) {
      throw FormatException('category $id has no adhkar');
    }
    return AdhkarCategory(
      id: id,
      title: title.trim(),
      items: [
        for (final item in items)
          Dhikr.fromJson((item as Map).cast<String, Object?>()),
      ],
    );
  }
}

/// Where the text comes from, carried with the corpus so the section can
/// show the credit and so a wrong build is visible in the data itself.
final class AdhkarSource {
  const AdhkarSource({
    required this.bookAr,
    required this.authorAr,
    required this.dataset,
    required this.datasetUrl,
    required this.datasetCommit,
    required this.datasetSha256,
    required this.datasetLicense,
  });

  final String bookAr;
  final String authorAr;
  final String dataset;
  final String datasetUrl;
  final String datasetCommit;
  final String datasetSha256;
  final String datasetLicense;

  factory AdhkarSource.fromJson(Map<String, Object?> json) => AdhkarSource(
        bookAr: _required(json, 'book_ar'),
        authorAr: _required(json, 'author_ar'),
        dataset: _required(json, 'dataset'),
        datasetUrl: _required(json, 'dataset_url'),
        datasetCommit: _required(json, 'dataset_commit'),
        datasetSha256: _required(json, 'dataset_sha256'),
        datasetLicense: _required(json, 'dataset_license'),
      );

  static String _required(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.isEmpty) {
      throw FormatException('source field "$key" is missing');
    }
    return value;
  }

  /// One-line credit for the section header.
  String get creditLine => '$bookAr — $authorAr';
}

/// The whole book as shipped.
final class AdhkarCorpus {
  const AdhkarCorpus({required this.source, required this.categories});

  final AdhkarSource source;
  final List<AdhkarCategory> categories;

  int get totalDhikr =>
      categories.fold(0, (sum, category) => sum + category.items.length);

  Dhikr? dhikrById(String id) {
    for (final category in categories) {
      for (final dhikr in category.items) {
        if (dhikr.id == id) return dhikr;
      }
    }
    return null;
  }

  AdhkarCategory? categoryOf(Dhikr dhikr) {
    for (final category in categories) {
      if (category.items.any((item) => item.id == dhikr.id)) return category;
    }
    return null;
  }

  factory AdhkarCorpus.fromJson(Map<String, Object?> json) {
    final meta = json['meta'];
    final categories = json['categories'];
    if (meta is! Map) throw const FormatException('corpus has no meta block');
    if (categories is! List || categories.isEmpty) {
      throw const FormatException('corpus has no categories');
    }
    final parsed = [
      for (final category in categories)
        AdhkarCategory.fromJson((category as Map).cast<String, Object?>()),
    ];
    final seen = <String>{};
    for (final category in parsed) {
      for (final dhikr in category.items) {
        if (!seen.add(dhikr.id)) {
          throw FormatException('duplicate dhikr id ${dhikr.id}');
        }
      }
    }
    return AdhkarCorpus(
      source: AdhkarSource.fromJson(meta.cast<String, Object?>()),
      categories: parsed,
    );
  }
}
