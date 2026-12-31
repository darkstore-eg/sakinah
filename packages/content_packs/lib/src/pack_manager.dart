/// The library's controller: the catalog on the CDN, the packs on the
/// device, and the one download running at a time.
///
/// Everything the screen needs is a [PackState] per pack, and every change
/// notifies, so the screen is a plain rebuild over that list. The manager
/// owns no UI and no files of its own: it composes the catalog parse, the
/// downloader and the store, which is what makes the whole thing testable
/// without a phone.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'pack_catalog.dart';
import 'pack_downloader.dart';
import 'pack_problem.dart';
import 'pack_store.dart';

/// What the library shows for one pack.
enum PackStatus {
  /// Nothing on the device, and nothing to resume.
  notInstalled,

  /// A download that stopped part way: the bytes are on the device and the
  /// next tap continues from them.
  partial,

  downloading,
  verifying,
  installed,

  /// Installed, and the catalog carries a newer version.
  updateAvailable,
  failed,
}

/// One row in the library.
final class PackState {
  const PackState({
    required this.entry,
    required this.status,
    this.received = 0,
    this.installed,
    this.message,
  });

  final PackEntry entry;
  final PackStatus status;

  /// Bytes on disk for the running download, including a resumed prefix.
  final int received;

  /// The installed record, when there is one.
  final InstalledPack? installed;

  /// Why the last attempt failed, in Arabic, or null.
  final String? message;

  String get id => entry.id;
  String get nameAr => entry.nameAr;
  int get totalBytes => entry.sizeBytes;

  /// 0 to 1, for the progress bar. A resumed download starts where the part
  /// file ended, not at zero.
  double get progress {
    if (totalBytes <= 0) return 0;
    return (received / totalBytes).clamp(0.0, 1.0);
  }

  /// Whether the pack's files are usable right now.
  bool get isUsable =>
      status == PackStatus.installed || status == PackStatus.updateAvailable;

  bool get isBusy =>
      status == PackStatus.downloading || status == PackStatus.verifying;
}

/// Fetches the catalog document. The app passes the HTTPS one; tests pass a
/// fake, which is why no test here touches the network.
typedef CatalogFetch = Future<String> Function(Uri url);

/// The library.
final class PackManager extends ChangeNotifier {
  PackManager({
    required this.store,
    required this.downloader,
    required this.catalogUrl,
    required this.catalogFetch,
    this.catalogCachePath,
  });

  final PackStore store;
  final PackDownloader downloader;
  final Uri catalogUrl;
  final CatalogFetch catalogFetch;

  /// Where the last catalog that parsed is kept, so the library still has
  /// pack names and sizes offline. Null keeps none (tests).
  final String? catalogCachePath;

  PackCatalog _catalog = PackCatalog.empty;
  List<PackState> _packs = const <PackState>[];
  final Map<String, PackState> _byId = <String, PackState>{};
  final Map<String, bool> _cancel = <String, bool>{};
  bool _loading = false;
  String? _catalogError;
  bool _disposed = false;

  List<PackState> get packs => _packs;

  /// True while the catalog is being fetched.
  bool get catalogLoading => _loading;

  /// Why the catalog could not be read, or null. When it is set the library
  /// still lists what is installed and whatever the last catalog said.
  String? get catalogError => _catalogError;

  /// The catalog in hand, which may be the cached one.
  PackCatalog get catalog => _catalog;

  PackState? stateOf(String id) => _byId[id];

  /// Reads the catalog, then merges it with what is on the device.
  ///
  /// A failure is not fatal: the cached catalog (if any) and the installed
  /// packs stay on screen, with one line saying the list may be old.
  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    _notify();
    PackCatalog? loaded;
    String? problem;
    try {
      final body = await catalogFetch(catalogUrl);
      loaded = PackCatalog.parse(body);
    } on PackException catch (error) {
      problem = error.message;
    } on Object {
      problem = 'مفيش اتصال بالسيرفر. اتأكد من النت وجرّب تاني.';
    }
    if (loaded != null) {
      _catalog = loaded;
      _catalogError = null;
      await _writeCache(loaded);
    } else {
      final cached = await _readCache();
      if (cached != null) {
        _catalog = cached;
        _catalogError =
            '${problem ?? 'مفيش اتصال.'} '
            'بنعرض آخر قايمة محفوظة على الجهاز.';
      } else {
        _catalog = PackCatalog.empty;
        _catalogError = problem ?? 'مفيش اتصال بالسيرفر.';
      }
    }
    _loading = false;
    await _rebuild();
    _notify();
  }

  /// Downloads and installs [id]. Safe to call while another pack is
  /// downloading: each pack has its own part file, and the store writes
  /// them one at a time.
  Future<void> install(String id) async {
    final entry = _catalog.byId(id);
    if (entry == null) return;
    _cancel[id] = false;
    _set(
      PackState(
        entry: entry,
        status: PackStatus.downloading,
        received: downloader.partialBytes(entry),
        installed: _byId[id]?.installed,
      ),
    );
    try {
      final file = await downloader.download(
        entry,
        isCancelled: () => _cancel[id] ?? false,
        onProgress: (received, total) {
          final current = _byId[id];
          if (current == null || current.status != PackStatus.downloading) {
            return;
          }
          _set(
            PackState(
              entry: entry,
              status: PackStatus.downloading,
              received: received,
              installed: current.installed,
            ),
          );
        },
      );
      _set(
        PackState(
          entry: entry,
          status: PackStatus.verifying,
          received: entry.sizeBytes,
          installed: _byId[id]?.installed,
        ),
      );
      final record = await store.install(entry, file);
      _set(
        PackState(
          entry: entry,
          status: PackStatus.installed,
          received: entry.sizeBytes,
          installed: record,
        ),
      );
    } on PackException catch (error) {
      _set(
        PackState(
          entry: entry,
          status: error.problem == PackProblem.cancelled
              ? _stoppedStatus(entry)
              : PackStatus.failed,
          received: downloader.partialBytes(entry),
          installed: _byId[id]?.installed,
          message: error.message,
        ),
      );
    } finally {
      _cancel.remove(id);
    }
  }

  /// Stops the running download of [id] and keeps what landed.
  void cancel(String id) {
    _cancel[id] = true;
  }

  /// Removes the pack's files and its record.
  Future<void> remove(String id) async {
    final state = _byId[id];
    try {
      await store.remove(id);
    } on PackException catch (error) {
      if (state != null) {
        _set(
          PackState(
            entry: state.entry,
            status: state.status,
            received: state.received,
            installed: state.installed,
            message: error.message,
          ),
        );
      }
      return;
    }
    final entry = _catalog.byId(id);
    if (entry != null) {
      await downloader.discard(entry);
      _set(PackState(entry: entry, status: PackStatus.notInstalled));
    } else {
      await _rebuild();
      _notify();
    }
  }

  /// True when the pack has bytes on the device from an earlier attempt.
  bool hasPartial(String id) {
    final entry = _catalog.byId(id);
    if (entry == null) return false;
    final have = downloader.partialBytes(entry);
    return have > 0 && have < entry.sizeBytes;
  }

  /// Every database the app should search or read: the installed packs of
  /// one [kind], with the path of the file inside each.
  List<PackFile> installedFiles(PackKind kind) {
    return <PackFile>[
      for (final state in _packs)
        if (state.isUsable && state.entry.kind == kind)
          if (store.databaseFile(state.id, pack: state.installed)
              case final file?)
            if (file.existsSync())
              PackFile(
                id: state.id,
                path: file.path,
                editionId:
                    state.entry.edition?.id ?? state.installed?.editionId,
                nameAr: state.entry.nameAr,
              ),
    ];
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _set(PackState state) {
    _byId[state.id] = state;
    _packs = <PackState>[
      for (final row in _packs)
        if (row.id == state.id) state else row,
    ];
    if (!_packs.any((row) => row.id == state.id)) {
      _packs = <PackState>[..._packs, state];
    }
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  PackStatus _stoppedStatus(PackEntry entry) =>
      downloader.partialBytes(entry) > 0
      ? PackStatus.partial
      : PackStatus.notInstalled;

  /// The list in catalog order, then any installed pack the catalog no
  /// longer lists (so it can still be removed), with the status each one
  /// has right now.
  Future<void> _rebuild() async {
    final installed = <String, InstalledPack>{
      for (final pack in await store.installed()) pack.id: pack,
    };
    final next = <PackState>[];
    final seen = <String>{};
    for (final entry in _catalog.packs) {
      seen.add(entry.id);
      final record = installed[entry.id];
      final running = _byId[entry.id];
      if (running != null &&
          (running.status == PackStatus.downloading ||
              running.status == PackStatus.verifying ||
              running.status == PackStatus.failed)) {
        next.add(running);
        continue;
      }
      if (record == null) {
        next.add(
          PackState(
            entry: entry,
            status: hasPartial(entry.id)
                ? PackStatus.partial
                : PackStatus.notInstalled,
            received: downloader.partialBytes(entry),
          ),
        );
        continue;
      }
      next.add(
        PackState(
          entry: entry,
          status: _compareVersions(entry.version, record.version) > 0
              ? PackStatus.updateAvailable
              : PackStatus.installed,
          received: entry.sizeBytes,
          installed: record,
        ),
      );
    }
    // An installed pack that left the catalog: keep it listed so the
    // reader can see what is on the device and free the space.
    for (final record in installed.values) {
      if (seen.contains(record.id)) continue;
      next.add(
        PackState(
          entry: PackEntry(
            id: record.id,
            nameAr: record.nameAr,
            descriptionAr: '',
            version: record.version,
            url: Uri.parse('https://bixel-studio.pages.dev/packs/${record.id}'),
            sizeBytes: record.sizeBytes,
            sha256: '0'.padRight(64, '0'),
            kind: record.kind,
            edition: null,
          ),
          status: PackStatus.installed,
          received: record.sizeBytes,
          installed: record,
        ),
      );
    }
    _packs = next;
    _byId
      ..clear()
      ..addEntries(next.map((state) => MapEntry(state.id, state)));
  }

  Future<void> _writeCache(PackCatalog catalog) async {
    final path = catalogCachePath;
    if (path == null) return;
    try {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsString(
        '{"schema":${catalog.schema},'
        '"updated_at":${_jsonString(catalog.updatedAt)},'
        '"packs":[${catalog.packs.map(_entryJson).join(',')}]}',
        flush: true,
      );
    } on FileSystemException {
      // The cache is a convenience; the catalog in memory is the truth.
    }
  }

  Future<PackCatalog?> _readCache() async {
    final path = catalogCachePath;
    if (path == null) return null;
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      return PackCatalog.parse(await file.readAsString());
    } on Object {
      return null;
    }
  }

  static String _entryJson(PackEntry entry) {
    final edition = entry.edition;
    return '{'
        '"id":${_jsonString(entry.id)},'
        '"name":${_jsonString(entry.nameAr)},'
        '"description":${_jsonString(entry.descriptionAr)},'
        '"version":${_jsonString(entry.version)},'
        '"kind":${_jsonString(entry.kind.wire)},'
        '"format":${_jsonString(entry.format?.wire ?? '')},'
        '"size":${entry.sizeBytes},'
        '${entry.unpackedBytes == null ? '' : '"unpacked_size":${entry.unpackedBytes},'}'
        '"sha256":${_jsonString(entry.sha256)},'
        '"url":${_jsonString(entry.url.toString())},'
        '"books":[${entry.books.map(_jsonString).join(',')}]'
        '${edition == null ? '' : ',"edition":{'
                  '"id":${_jsonString(edition.id)},'
                  '"name_ar":${_jsonString(edition.nameAr)},'
                  '"author_ar":${_jsonString(edition.authorAr)},'
                  '"source":${_jsonString(edition.source)},'
                  '"licence":${_jsonString(edition.licence)}}'}'
        '}';
  }

  static String _jsonString(String value) => jsonEncode(value);
}

/// A database one installed pack put on the device.
final class PackFile {
  const PackFile({
    required this.id,
    required this.path,
    this.editionId,
    this.nameAr = '',
  });

  final String id;
  final String path;

  /// The tafsir edition inside a tafsir pack, when the catalog named it.
  final String? editionId;

  final String nameAr;
}

/// Compares two dotted version strings, numerically per part.
///
/// A version that is not dotted numbers falls back to a string compare, so
/// an unexpected value can never make the library offer a downgrade.
int _compareVersions(String a, String b) {
  final left = a.split('.');
  final right = b.split('.');
  final length = left.length > right.length ? left.length : right.length;
  for (var i = 0; i < length; i++) {
    final l = i < left.length ? int.tryParse(left[i]) : 0;
    final r = i < right.length ? int.tryParse(right[i]) : 0;
    if (l == null || r == null) return a.compareTo(b);
    if (l != r) return l < r ? -1 : 1;
  }
  return 0;
}
