/// What is installed, where it lives, and how a download becomes a pack.
///
/// The registry is one small JSON file next to the pack directories. It is
/// the app's own record, never the CDN's: a pack is "installed" because its
/// files are on disk and its entry says so, not because the catalog lists
/// it. That is what makes the library work with no connection at all.
library;

import 'dart:convert';
import 'dart:io';

import 'pack_catalog.dart';
import 'pack_problem.dart';

/// One pack on the device.
final class InstalledPack {
  const InstalledPack({
    required this.id,
    required this.version,
    required this.nameAr,
    required this.kind,
    required this.files,
    required this.sizeBytes,
    this.editionId,
    this.installedAt = '',
  });

  final String id;
  final String version;
  final String nameAr;
  final PackKind kind;

  /// File names inside the pack's own directory. The first one is the
  /// database the app opens.
  final List<String> files;

  /// The downloaded size, as the catalog gave it. Shown in the library and
  /// used to total up what the packs take on the device.
  final int sizeBytes;

  /// Set for a tafsir pack.
  final String? editionId;

  /// ISO-8601, for the library's "installed on" line.
  final String installedAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'version': version,
    'name_ar': nameAr,
    'kind': kind.wire,
    'files': files,
    'size': sizeBytes,
    if (editionId != null) 'edition_id': editionId,
    if (installedAt.isNotEmpty) 'installed_at': installedAt,
  };

  static InstalledPack? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final version = raw['version'];
    final files = raw['files'];
    if (id is! String || id.isEmpty) return null;
    if (version is! String || version.isEmpty) return null;
    if (files is! List) return null;
    return InstalledPack(
      id: id,
      version: version,
      nameAr: raw['name_ar'] is String ? raw['name_ar'] as String : id,
      kind: PackKind.parse(raw['kind'] is String ? raw['kind'] as String : null),
      files: <String>[
        for (final file in files)
          if (file is String && file.isNotEmpty) file,
      ],
      sizeBytes: raw['size'] is int ? raw['size'] as int : 0,
      editionId: raw['edition_id'] is String
          ? raw['edition_id'] as String
          : null,
      installedAt: raw['installed_at'] is String
          ? raw['installed_at'] as String
          : '',
    );
  }
}

/// Where the registry document is kept. An interface so the store can be
/// tested without a device, and so the app decides the directory.
abstract interface class PackRegistryStore {
  Future<String?> read();
  Future<void> write(String document);
}

/// The registry beside the packs, in the app's support directory.
final class FilePackRegistryStore implements PackRegistryStore {
  const FilePackRegistryStore(this.path);

  final String path;

  @override
  Future<String?> read() async {
    final file = File(path);
    try {
      if (!file.existsSync()) return null;
      return await file.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(String document) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    // Written beside and renamed: a half-written registry would lose every
    // installed pack's record at once.
    final temporary = File('$path.tmp');
    await temporary.writeAsString(document, flush: true);
    await temporary.rename(path);
  }
}

/// The registry, in memory. Used by every test that is not about the file.
final class MemoryPackRegistryStore implements PackRegistryStore {
  MemoryPackRegistryStore([this._document]);

  String? _document;

  String? get document => _document;

  @override
  Future<String?> read() async => _document;

  @override
  Future<void> write(String document) async => _document = document;
}

/// The packs on the device: install, remove, and the list the library shows.
final class PackStore {
  PackStore({
    required this.root,
    PackRegistryStore? registry,
    DateTime Function()? now,
  }) : _registry = registry ?? FilePackRegistryStore('${root.path}/registry.json'),
       _now = now ?? DateTime.now;

  /// The directory that holds one sub-directory per pack.
  final Directory root;

  final PackRegistryStore _registry;
  final DateTime Function() _now;

  Directory packDirectory(String id) => Directory('${root.path}/$id');

  /// The database a pack installed, or null when it is not installed.
  File? databaseFile(String id, {InstalledPack? pack}) {
    final files = (pack ?? _cache[id])?.files ?? const <String>[];
    if (files.isEmpty) return null;
    return File('${root.path}/$id/${files.first}');
  }

  Map<String, InstalledPack> _cache = <String, InstalledPack>{};
  bool _loaded = false;

  /// Everything installed, newest first.
  Future<List<InstalledPack>> installed() async {
    await _load();
    final packs = _cache.values.toList()
      ..sort((a, b) => b.installedAt.compareTo(a.installedAt));
    return packs;
  }

  /// The installed record for [id], or null.
  Future<InstalledPack?> find(String id) async {
    await _load();
    return _cache[id];
  }

  /// Unpacks [downloaded] into the pack's own directory and records it.
  ///
  /// The pack's files are written into a staging directory and the
  /// directory is renamed into place, so a failure half way leaves the
  /// previously installed version untouched rather than a half-replaced
  /// one. On success the downloaded file is deleted: the pack on disk is
  /// the unpacked database.
  Future<InstalledPack> install(PackEntry entry, File downloaded) async {
    await _load();
    final staging = Directory('${root.path}/.install-${entry.id}');
    try {
      if (staging.existsSync()) await staging.delete(recursive: true);
      await staging.create(recursive: true);
      final name = entry.unpackedFileName;
      final target = File('${staging.path}/$name');
      if (entry.isCompressed) {
        await _gunzipTo(downloaded, target);
      } else {
        await downloaded.copy(target.path);
      }
      final unpacked = await target.length();
      final expected = entry.unpackedBytes;
      if (expected != null && unpacked != expected) {
        throw PackException(
          PackProblem.unpackFailed,
          'الحزمة اتفكّت بحجم مختلف عن المسجّل '
              '($unpacked من $expected بايت)، فمش بنثبّتها.',
          packId: entry.id,
        );
      }
      await _checkSqlite(target, entry);
      final destination = packDirectory(entry.id);
      if (destination.existsSync()) await destination.delete(recursive: true);
      await staging.rename(destination.path);
      final record = InstalledPack(
        id: entry.id,
        version: entry.version,
        nameAr: entry.nameAr,
        kind: entry.kind,
        files: <String>[name],
        sizeBytes: entry.sizeBytes,
        editionId: entry.edition?.id,
        installedAt: _now().toUtc().toIso8601String(),
      );
      _cache = <String, InstalledPack>{..._cache, entry.id: record};
      await _save();
      await _deleteQuietly(downloaded);
      return record;
    } on PackException {
      await _deleteQuietly(staging);
      rethrow;
    } on FileSystemException catch (error) {
      await _deleteQuietly(staging);
      throw PackException(
        PackProblem.disk,
        'مش قادرين نكتب الحزمة على الجهاز (${error.osError?.message ?? 'مساحة؟'}).',
        packId: entry.id,
      );
    }
  }

  /// Removes a pack and everything it put on the device. The app then
  /// drops it from search and from the tafsir list: the files are gone, so
  /// nothing can answer from them.
  Future<void> remove(String id) async {
    await _load();
    final directory = packDirectory(id);
    try {
      if (directory.existsSync()) await directory.delete(recursive: true);
    } on FileSystemException catch (error) {
      throw PackException(
        PackProblem.disk,
        'مش قادرين نمسح ملفات الحزمة (${error.osError?.message ?? 'صلاحيات؟'}).',
        packId: id,
      );
    }
    final next = <String, InstalledPack>{..._cache}..remove(id);
    _cache = next;
    await _save();
  }

  /// Reads the registry once. A registry that cannot be read is treated as
  /// empty: the packs' files are still there, and the next install writes
  /// the file again.
  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    final raw = await _registry.read();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final packs = decoded['packs'];
      if (packs is! List) return;
      final next = <String, InstalledPack>{};
      for (final item in packs) {
        final record = InstalledPack.fromJson(item);
        if (record != null) next[record.id] = record;
      }
      _cache = next;
    } on FormatException {
      // A corrupt registry loses the records, not the files: the library
      // offers the pack again and installing it replaces the directory.
    }
  }

  Future<void> _save() async {
    final document = jsonEncode(<String, Object?>{
      'schema': 1,
      'packs': <Object?>[for (final pack in _cache.values) pack.toJson()],
    });
    try {
      await _registry.write(document);
    } on FileSystemException catch (error) {
      throw PackException(
        PackProblem.registry,
        'اتنزّلت الحزمة بس مش قادرين نسجّل إنها متثبتة '
            '(${error.osError?.message ?? 'قرص؟'}).',
      );
    }
  }

  static Future<void> _gunzipTo(File source, File target) async {
    try {
      await source
          .openRead()
          .transform(gzip.decoder)
          .pipe(target.openWrite());
    } on Object {
      throw const PackException(
        PackProblem.unpackFailed,
        'الملف اللي وصل مش مضغوط بالطريقة المتوقعة، فمش بنفكّه.',
      );
    }
  }

  /// A pack's payload has to be a SQLite database: that is the whole
  /// contract, and a truncated or foreign file must not reach the reader.
  static Future<void> _checkSqlite(File file, PackEntry entry) async {
    final handle = await file.open();
    try {
      final header = await handle.read(16);
      const expected = <int>[
        0x53, 0x51, 0x4c, 0x69, 0x74, 0x65, 0x20, 0x66, //
        0x6f, 0x72, 0x6d, 0x61, 0x74, 0x20, 0x33, 0x00,
      ];
      if (header.length != expected.length) {
        throw PackException(
          PackProblem.unpackFailed,
          'ملف الحزمة صغير جدًا، فمش بنثبّته.',
          packId: entry.id,
        );
      }
      for (var i = 0; i < expected.length; i++) {
        if (header[i] != expected[i]) {
          throw PackException(
            PackProblem.unpackFailed,
            'ملف الحزمة مش قاعدة بيانات سليمة، فمش بنثبّته.',
            packId: entry.id,
          );
        }
      }
    } finally {
      await handle.close();
    }
  }

  static Future<void> _deleteQuietly(FileSystemEntity entity) async {
    try {
      if (entity.existsSync()) await entity.delete(recursive: true);
    } on FileSystemException {
      // Left on disk; the next install replaces the staging directory.
    }
  }
}
