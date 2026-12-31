import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'catalogue.dart';
import 'model.dart';

/// Thrown inside a download when the reader cancelled it. Never escapes
/// [RecitationDownloads.download]: the partial file is removed and the state
/// goes back to "not downloaded".
class DownloadCancelled implements Exception {}

/// Fetches bytes. Abstract so the download tests never touch the network.
abstract class FileDownloader {
  /// The size of [url] in bytes, or null when the host does not say.
  Future<int?> contentLength(Uri url);

  /// Write [url] into [target]. [onProgress] gets the bytes received so far
  /// and the total when the host announced one. [cancelled] is polled while
  /// the body streams; returning true aborts with [DownloadCancelled].
  Future<void> download(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() cancelled,
  });
}

/// The real downloader: a plain HTTPS GET, streamed to disk.
class HttpFileDownloader implements FileDownloader {
  HttpFileDownloader({HttpClient? http}) : _http = http ?? HttpClient();

  final HttpClient _http;
  static const Duration _timeout = Duration(seconds: 20);

  @override
  Future<int?> contentLength(Uri url) async {
    try {
      final request = await _http.headUrl(url).timeout(_timeout);
      final response = await request.close().timeout(_timeout);
      await response.drain<void>();
      if (response.statusCode != 200) return null;
      return response.contentLength > 0 ? response.contentLength : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> download(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() cancelled,
  }) async {
    final request = await _http.getUrl(url).timeout(_timeout);
    final response = await request.close().timeout(_timeout);
    if (response.statusCode != 200) {
      await response.drain<void>();
      throw RecitationUnavailable('السيرفر ردّ بحالة ${response.statusCode}');
    }
    final total = response.contentLength > 0 ? response.contentLength : null;
    final sink = target.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.timeout(_timeout)) {
        if (cancelled()) throw DownloadCancelled();
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
      await sink.flush();
      await sink.close();
    } on Object {
      await sink.close().catchError((Object _) {});
      rethrow;
    }
  }
}

/// One sura that is on the device.
@immutable
class DownloadRecord {
  const DownloadRecord({
    required this.recitation,
    required this.surah,
    required this.bytes,
  });

  final String recitation;
  final int surah;
  final int bytes;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'recitation': recitation,
    'surah': surah,
    'bytes': bytes,
  };

  static DownloadRecord? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final recitation = json['recitation'];
    final surah = json['surah'];
    final bytes = json['bytes'];
    if (recitation is! String || surah is! int || bytes is! int) return null;
    return DownloadRecord(recitation: recitation, surah: surah, bytes: bytes);
  }
}

/// The downloads on this device: what is on disk, what is arriving, and how
/// much space it takes.
///
/// One JSON index in [root] (`downloads.json`) records what was downloaded,
/// so a restart does not have to guess from file names. A file missing from
/// disk is dropped from the index at load; a corrupt index is treated as
/// empty rather than crashing the section.
class RecitationDownloads extends ChangeNotifier {
  RecitationDownloads({
    required this.root,
    required this.downloader,
    required this.catalogue,
  });

  final Directory root;
  final FileDownloader downloader;
  final RecitationCatalogue catalogue;

  final Map<String, DownloadRecord> _records = <String, DownloadRecord>{};
  final Map<String, double> _progress = <String, double>{};
  final Map<String, bool> _cancel = <String, bool>{};
  final Map<String, String> _errors = <String, String>{};
  bool _loaded = false;

  /// The key one sura of one recitation is known by, everywhere in here.
  static String keyFor(String recitationCode, int surah) =>
      '$recitationCode/$surah';

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final index = File('${root.path}/downloads.json');
    try {
      if (!await index.exists()) return;
      final decoded = jsonDecode(await index.readAsString());
      if (decoded is! Map<String, dynamic>) return;
      final entries = decoded['entries'];
      if (entries is! List) return;
      for (final entry in entries) {
        final record = DownloadRecord.fromJson(entry);
        if (record == null) continue;
        final file = File(_pathFor(record.recitation, record.surah));
        if (!await file.exists()) continue;
        _records[keyFor(record.recitation, record.surah)] = record;
      }
    } on Object {
      // A record that cannot be read is a record with nothing in it: the
      // files on disk stay, and the reader can download again.
      _records.clear();
    } finally {
      notifyListeners();
    }
  }

  bool isDownloaded(String recitationCode, int surah) =>
      _records.containsKey(keyFor(recitationCode, surah));

  int? bytesFor(String recitationCode, int surah) =>
      _records[keyFor(recitationCode, surah)]?.bytes;

  /// The file for one sura, or null when it is not downloaded.
  File? fileFor(String recitationCode, int surah) {
    if (!_records.containsKey(keyFor(recitationCode, surah))) return null;
    return File(_pathFor(recitationCode, surah));
  }

  /// 0..1 while this sura is arriving, null otherwise.
  double? progressFor(String recitationCode, int surah) =>
      _progress[keyFor(recitationCode, surah)];

  /// The last failure for this sura, or null. Cleared when it is retried.
  String? errorFor(String recitationCode, int surah) =>
      _errors[keyFor(recitationCode, surah)];

  void clearError(String recitationCode, int surah) {
    if (_errors.remove(keyFor(recitationCode, surah)) != null) {
      notifyListeners();
    }
  }

  bool get isEmpty => _records.isEmpty;
  int get count => _records.length;
  int get totalBytes =>
      _records.values.fold(0, (sum, record) => sum + record.bytes);

  int downloadedFor(String recitationCode) => _records.values
      .where((record) => record.recitation == recitationCode)
      .length;

  int bytesForRecitation(String recitationCode) => _records.values
      .where((record) => record.recitation == recitationCode)
      .fold(0, (sum, record) => sum + record.bytes);

  /// Download one sura. Does nothing when it is already on disk or already
  /// arriving. Every failure ends as [errorFor] text, never an exception.
  Future<void> download(Reciter reciter, int surah) async {
    final key = keyFor(reciter.recitationCode, surah);
    if (_records.containsKey(key) || _progress.containsKey(key)) return;
    _errors.remove(key);
    _cancel[key] = false;
    _progress[key] = 0;
    notifyListeners();

    final target = File(_pathFor(reciter.recitationCode, surah));
    final partial = File('${target.path}.part');
    try {
      final audio = await catalogue.surahs(reciter.recitationCode);
      SurahAudio? entry;
      for (final candidate in audio) {
        if (candidate.surah == surah) {
          entry = candidate;
          break;
        }
      }
      if (entry == null) {
        throw RecitationUnavailable('مفيش تلاوة للسورة دي عند القارئ ده');
      }
      await target.parent.create(recursive: true);
      if (await partial.exists()) await partial.delete();
      await downloader.download(
        Uri.parse(entry.url),
        partial,
        onProgress: (received, total) {
          if (total == null || total <= 0) return;
          _progress[key] = (received / total).clamp(0.0, 1.0);
          notifyListeners();
        },
        cancelled: () => _cancel[key] == true,
      );
      if (await target.exists()) await target.delete();
      await partial.rename(target.path);
      _records[key] = DownloadRecord(
        recitation: reciter.recitationCode,
        surah: surah,
        bytes: await target.length(),
      );
      await _save();
    } on DownloadCancelled {
      await _removeQuietly(partial);
    } on RecitationUnavailable catch (error) {
      await _removeQuietly(partial);
      _errors[key] = error.message;
    } on Object {
      await _removeQuietly(partial);
      _errors[key] = 'التنزيل وقف. جرّب تاني.';
    } finally {
      _progress.remove(key);
      _cancel.remove(key);
      notifyListeners();
    }
  }

  /// Ask the download of this sura to stop. The partial file is removed by
  /// the download itself.
  void cancel(String recitationCode, int surah) {
    final key = keyFor(recitationCode, surah);
    if (!_progress.containsKey(key)) return;
    _cancel[key] = true;
  }

  Future<void> delete(String recitationCode, int surah) async {
    final key = keyFor(recitationCode, surah);
    _records.remove(key);
    _errors.remove(key);
    await _removeQuietly(File(_pathFor(recitationCode, surah)));
    await _save();
    notifyListeners();
  }

  Future<void> deleteAll() async {
    _records.clear();
    _errors.clear();
    try {
      if (await root.exists()) {
        await for (final entity in root.list(followLinks: false)) {
          if (entity is! File) continue;
          if (entity.path.endsWith('downloads.json')) continue;
          await _removeQuietly(entity);
        }
      }
    } on Object {
      // A directory that cannot be listed leaves what it holds; the index is
      // already empty, so the section stops offering those files.
    }
    await _save();
    notifyListeners();
  }

  String _pathFor(String recitationCode, int surah) {
    final folder = recitationCode.replaceAll('/', '_');
    final name = surah.toString().padLeft(3, '0');
    return '${root.path}/$folder/$name.mp3';
  }

  Future<void> _save() async {
    try {
      await root.create(recursive: true);
      final file = File('${root.path}/downloads.json');
      final temp = File('${file.path}.tmp');
      final payload = jsonEncode(<String, dynamic>{
        'version': 1,
        'entries': <Map<String, dynamic>>[
          for (final record in _records.values) record.toJson(),
        ],
      });
      await temp.writeAsString(payload, flush: true);
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
    } on Object {
      // The download itself succeeded; losing the index only costs a
      // re-download prompt on the next launch, so it does not fail the tap.
    }
  }

  Future<void> _removeQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on Object {
      // Nothing to do: the file is either gone or not ours to remove.
    }
  }
}
