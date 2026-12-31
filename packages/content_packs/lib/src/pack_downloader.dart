/// Downloading one pack, with the three things a phone connection makes
/// necessary: it can be paused, it can be checked, and it can be resumed.
///
/// The download is written to `<id>.part` and only becomes a pack after its
/// size and sha256 match what the catalog said. A connection that drops
/// keeps the part file, so the next attempt asks the server for the rest
/// instead of starting over; a file that arrives wrong is deleted, because
/// keeping bytes that failed a check would only poison the next attempt.
library;

import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart' show Digest, sha256;

import 'pack_catalog.dart';
import 'pack_http.dart';
import 'pack_problem.dart';

/// Reports how far a download got: bytes on disk, and the total the catalog
/// promised (never null, so a progress bar always has a denominator).
typedef PackProgress = void Function(int received, int total);

/// Downloads pack files.
final class PackDownloader {
  PackDownloader({
    required PackHttpGet get,
    required Directory directory,
  }) : this._(get, directory);

  PackDownloader._(this._get, this._directory);

  final PackHttpGet _get;

  /// Where the `.part` files live. The same directory the installed packs
  /// go in, so a full disk fails in one place.
  final Directory _directory;

  /// The bytes already downloaded for [entry], or 0.
  int partialBytes(PackEntry entry) {
    final part = _partFile(entry);
    try {
      return part.existsSync() ? part.lengthSync() : 0;
    } on FileSystemException {
      return 0;
    }
  }

  /// Throws the partial file away. Called when the user cancels and means
  /// it, and after a file that failed its check.
  Future<void> discard(PackEntry entry) async {
    final part = _partFile(entry);
    try {
      if (part.existsSync()) await part.delete();
    } on FileSystemException {
      // Nothing to discard, or nothing we can do about it: either way the
      // next download starts from whatever is there and checks it again.
    }
  }

  /// Downloads [entry] into `<id>.part` and returns the file once its size
  /// and sha256 match the catalog.
  ///
  /// [onProgress] is called as the bytes land. [isCancelled] is asked
  /// between chunks: a true answer stops the download, keeps the part file
  /// and throws [PackProblem.cancelled].
  Future<File> download(
    PackEntry entry, {
    PackProgress? onProgress,
    bool Function()? isCancelled,
  }) async {
    await _directory.create(recursive: true);
    final part = _partFile(entry);
    var have = partialBytes(entry);
    if (have > entry.sizeBytes) {
      // A part file longer than the file cannot be a prefix of it: it
      // belongs to another version of the pack.
      await discard(entry);
      have = 0;
    }

    final PackResponse response;
    try {
      response = await _get(entry.url, fromByte: have > 0 ? have : null);
    } on Object {
      throw PackException(
        PackProblem.offline,
        'مفيش اتصال بالسيرفر. اتأكد من النت وجرّب تاني.',
        packId: entry.id,
      );
    }

    if (response.statusCode != HttpStatus.ok &&
        response.statusCode != HttpStatus.partialContent) {
      throw PackException(
        PackProblem.httpStatus,
        response.statusCode == HttpStatus.notFound
            ? 'ملف الحزمة مش موجود على السيرفر دلوقتي (${response.statusCode}).'
            : 'السيرفر رفض التنزيل (${response.statusCode}). جرّب تاني بعد شوية.',
        packId: entry.id,
      );
    }

    // A server that ignores the Range header sends the whole file again.
    // Appending it to what we have would produce a file twice as long.
    final resuming = have > 0 && response.isPartial;
    if (!resuming) have = 0;

    final total = entry.sizeBytes;
    var received = have;
    if (onProgress != null) onProgress(received, total);

    final sink = part.openWrite(
      mode: resuming ? FileMode.append : FileMode.write,
    );
    try {
      await for (final chunk in response.body) {
        if (isCancelled?.call() ?? false) {
          await sink.flush();
          await sink.close();
          throw PackException(
            PackProblem.cancelled,
            'التنزيل اتوقف. الجزء اللي نزل محفوظ، وتقدر تكمّل من مكانه.',
            packId: entry.id,
          );
        }
        received += chunk.length;
        if (received > total) {
          throw PackException(
            PackProblem.tooLarge,
            'الملف اللي وصل أكبر من حجمه المسجّل. اتشال، وجرّب تاني.',
            packId: entry.id,
          );
        }
        sink.add(chunk);
        if (onProgress != null) onProgress(received, total);
      }
      await sink.flush();
      await sink.close();
    } on PackException catch (error) {
      await _closeQuietly(sink);
      // A file longer than the catalog says is not a prefix of the right
      // file, so it cannot be resumed. Everything else is kept.
      if (error.problem == PackProblem.tooLarge) {
        await discard(entry);
      } else {
        await _deleteIfTooLong(part, total);
      }
      rethrow;
    } on Object {
      await _closeQuietly(sink);
      await _deleteIfTooLong(part, total);
      throw PackException(
        PackProblem.offline,
        'النت قطع في نص التنزيل. الجزء اللي نزل محفوظ، '
            'دوس «كمّل» وبنكمّل من مكانه.',
        packId: entry.id,
      );
    }

    final landed = part.lengthSync();
    if (landed != total) {
      if (landed > total) await discard(entry);
      throw PackException(
        PackProblem.sizeMismatch,
        'الملف اللي وصل مش بالحجم المطلوب ($landed من $total بايت).',
        packId: entry.id,
      );
    }
    final digest = await _sha256OfFile(part);
    if (digest != entry.sha256) {
      await discard(entry);
      throw PackException(
        PackProblem.checksumMismatch,
        'الملف اللي وصل مش مطابق للنسخة الأصلية، فاتشال. جرّب تنزّله تاني.',
        packId: entry.id,
      );
    }
    return part;
  }

  File _partFile(PackEntry entry) =>
      File('${_directory.path}/${entry.id}.part');

  static Future<void> _closeQuietly(IOSink sink) async {
    try {
      await sink.flush();
      await sink.close();
    } on Object {
      // Already closed by the failure path.
    }
  }

  static Future<void> _deleteIfTooLong(File part, int total) async {
    try {
      if (part.existsSync() && part.lengthSync() > total) await part.delete();
    } on FileSystemException {
      // Leave it: the next attempt checks the size before it resumes.
    }
  }
}

/// The digest of a file, read in chunks: a pack can be tens of megabytes
/// and hashing it should not need that much memory.
Future<String> _sha256OfFile(File file) async {
  final sink = _DigestSink();
  final converter = sha256.startChunkedConversion(sink);
  final handle = await file.open();
  try {
    while (true) {
      final chunk = await handle.read(1 << 20);
      if (chunk.isEmpty) break;
      converter.add(chunk);
    }
  } finally {
    await handle.close();
  }
  converter.close();
  return sink.digest?.toString() ?? '';
}

final class _DigestSink implements Sink<Digest> {
  Digest? digest;

  @override
  void add(Digest data) => digest = data;

  @override
  void close() {}
}

/// The digest of a file, for callers outside this library (the bundled
/// asset check). Same chunked read.
Future<String> sha256OfFile(File file) => _sha256OfFile(file);

/// The digest of a file that is already on disk and small enough to read
/// at once. Used by tests and by the app's own asset checks.
String sha256Sync(File file) => sha256.convert(file.readAsBytesSync()).toString();
