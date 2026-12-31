/// The pack catalog: the one file on the CDN that lists what can be
/// downloaded.
///
/// Shape (`https://bixel-studio.pages.dev/packs/index.json`):
///
/// ```json
/// {
///   "schema": 1,
///   "updated_at": "2026-12-31",
///   "packs": [
///     {
///       "id": "tafsir-saadi",
///       "name": "تفسير السعدي",
///       "description": "…",
///       "kind": "tafsir",
///       "format": "sqlite-gz",
///       "version": "1.0.0",
///       "size": 4765492,
///       "unpacked_size": 49389568,
///       "sha256": "…",
///       "url": "https://…/tafsir-saadi.db.gz",
///       "books": [],
///       "edition": {"id": "saadi", "name_ar": "…", "author_ar": "…",
///                   "source": "…", "licence": "…"}
///     }
///   ]
/// }
/// ```
///
/// The parse is deliberately forgiving about fields it does not know and
/// strict about the ones it acts on: an entry without a usable `url`,
/// `size`, `sha256` or `id` is dropped, because downloading a file whose
/// bytes cannot be checked is worse than not offering it. One bad entry
/// never takes the catalog down with it.
library;

import 'dart:convert';

import 'pack_problem.dart';

/// What a pack is for. A build that does not know a kind still lists it —
/// the catalog is the CDN's, not the app's — but only the kinds the app can
/// actually use are offered for download.
enum PackKind {
  tafsir('tafsir'),
  books('books'),
  other('other');

  const PackKind(this.wire);

  /// The word in the catalog.
  final String wire;

  static PackKind parse(String? value) => switch (value) {
    'tafsir' => PackKind.tafsir,
    'books' => PackKind.books,
    _ => PackKind.other,
  };
}

/// How the downloaded file is stored: a SQLite database, optionally
/// gzipped.
enum PackFormat {
  sqlite('sqlite'),
  sqliteGzip('sqlite-gz');

  const PackFormat(this.wire);

  final String wire;

  bool get isCompressed => this == PackFormat.sqliteGzip;

  static PackFormat? parse(String? value) => switch (value) {
    'sqlite' => PackFormat.sqlite,
    'sqlite-gz' => PackFormat.sqliteGzip,
    null || '' => null,
    _ => null,
  };
}

/// The edition a tafsir pack carries. The pack's own database is the
/// authority; this copy is what the library screen can show before the file
/// is on the device.
final class PackEdition {
  const PackEdition({
    required this.id,
    required this.nameAr,
    this.authorAr = '',
    this.source = '',
    this.licence = '',
  });

  final String id;
  final String nameAr;
  final String authorAr;
  final String source;
  final String licence;

  static PackEdition? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _string(raw['id']);
    final name = _string(raw['name_ar']);
    if (id == null || name == null) return null;
    return PackEdition(
      id: id,
      nameAr: name,
      authorAr: _string(raw['author_ar']) ?? '',
      source: _string(raw['source']) ?? '',
      licence: _string(raw['licence']) ?? '',
    );
  }
}

/// One downloadable pack.
final class PackEntry {
  const PackEntry({
    required this.id,
    required this.nameAr,
    required this.descriptionAr,
    required this.version,
    required this.url,
    required this.sizeBytes,
    required this.sha256,
    required this.kind,
    this.format,
    this.unpackedBytes,
    this.books = const <String>[],
    this.edition,
  });

  final String id;
  final String nameAr;
  final String descriptionAr;

  /// The pack's own version. It is compared with the installed one: a
  /// higher version is an update, the same version is up to date, and a
  /// lower one is not offered at all.
  final String version;

  final Uri url;

  /// The exact number of bytes to expect from the server.
  final int sizeBytes;

  /// The sha256 of those bytes, lower-case hex.
  final String sha256;

  final PackKind kind;

  /// Null when the catalog does not say. The downloader then decides from
  /// the file name: a `.gz` is compressed.
  final PackFormat? format;

  /// The size after unpacking, when the catalog says. Checked when present.
  final int? unpackedBytes;

  /// The books inside a books pack, for the library screen. Empty for a
  /// tafsir pack.
  final List<String> books;

  /// Set for a tafsir pack.
  final PackEdition? edition;

  /// Whether the file needs unpacking: the catalog says so, or the name
  /// ends in `.gz`.
  bool get isCompressed =>
      (format ?? (url.path.endsWith('.gz') ? PackFormat.sqliteGzip : null))
          ?.isCompressed ??
      false;

  /// The name of the file after unpacking: the last path segment, minus the
  /// `.gz`. That is the name the registry records, so the app and the build
  /// tool agree without a second field.
  String get unpackedFileName {
    final last = url.pathSegments.isEmpty
        ? '$id.db'
        : url.pathSegments.last;
    if (last.isEmpty) return '$id.db';
    return isCompressed && last.endsWith('.gz')
        ? last.substring(0, last.length - 3)
        : last;
  }

  static PackEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _string(raw['id']);
    final name = _string(raw['name']);
    final version = _string(raw['version']);
    final size = _int(raw['size'] ?? raw['size_bytes']);
    final sha = _string(raw['sha256']);
    final url = Uri.tryParse(_string(raw['url']) ?? '');
    if (id == null || name == null || version == null) return null;
    if (size == null || size <= 0) return null;
    if (sha == null || !_isSha256(sha)) return null;
    if (url == null || url.scheme != 'https' || url.host.isEmpty) return null;
    return PackEntry(
      id: id,
      nameAr: name,
      descriptionAr: _string(raw['description']) ?? '',
      version: version,
      url: url,
      sizeBytes: size,
      sha256: sha.toLowerCase(),
      kind: PackKind.parse(_string(raw['kind'])),
      format: PackFormat.parse(_string(raw['format'])),
      unpackedBytes: _int(raw['unpacked_size']),
      books: _strings(raw['books']),
      edition: PackEdition.fromJson(raw['edition']),
    );
  }
}

/// The whole catalog.
final class PackCatalog {
  const PackCatalog({
    required this.packs,
    this.updatedAt = '',
    this.schema = supportedSchema,
  });

  /// The catalog shape this build reads. A newer one is not guessed at.
  static const int supportedSchema = 1;

  final List<PackEntry> packs;
  final String updatedAt;
  final int schema;

  static const PackCatalog empty = PackCatalog(packs: <PackEntry>[]);

  PackEntry? byId(String id) {
    for (final pack in packs) {
      if (pack.id == id) return pack;
    }
    return null;
  }

  /// Reads the catalog the CDN served.
  ///
  /// Throws [PackException] with [PackProblem.catalogUnreadable] when the
  /// document is not a catalog this build can use: a JSON array, a missing
  /// `packs` list, a schema from the future, or nothing usable in it. An
  /// empty `packs` list is a real answer, not a failure.
  static PackCatalog parse(String body) {
    final Object? decoded;
    try {
      decoded = _decodeJson(body);
    } on FormatException {
      throw const PackException(
        PackProblem.catalogUnreadable,
        'ملف الكتالوج على السيرفر مش صالح، فمش عارفين نعرض الحزم.',
      );
    }
    if (decoded is! Map) {
      throw const PackException(
        PackProblem.catalogUnreadable,
        'ملف الكتالوج على السيرفر مش صالح، فمش عارفين نعرض الحزم.',
      );
    }
    final schema = _int(decoded['schema']) ?? supportedSchema;
    if (schema > supportedSchema) {
      throw const PackException(
        PackProblem.catalogUnreadable,
        'الكتالوج أحدث من النسخة دي من التطبيق. حدّث التطبيق عشان تشوف الحزم.',
      );
    }
    final raw = decoded['packs'];
    if (raw is! List) {
      throw const PackException(
        PackProblem.catalogUnreadable,
        'ملف الكتالوج على السيرفر مش صالح، فمش عارفين نعرض الحزم.',
      );
    }
    final packs = <PackEntry>[];
    final seen = <String>{};
    for (final item in raw) {
      final entry = PackEntry.fromJson(item);
      // A repeated id would make the library show one pack twice and the
      // registry keep whichever installed last. First one wins.
      if (entry == null || !seen.add(entry.id)) continue;
      packs.add(entry);
    }
    return PackCatalog(
      packs: packs,
      updatedAt: _string(decoded['updated_at']) ?? '',
      schema: schema,
    );
  }
}

Object? _decodeJson(String body) => jsonDecode(body);

String? _string(Object? value) {
  if (value is String) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  return null;
}

int? _int(Object? value) => switch (value) {
  int() => value,
  num() => value.toInt(),
  String() => int.tryParse(value.trim()),
  _ => null,
};

List<String> _strings(Object? value) {
  if (value is! List) return const <String>[];
  return <String>[for (final item in value) ?_string(item)];
}

bool _isSha256(String value) =>
    value.length == 64 && RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(value);
