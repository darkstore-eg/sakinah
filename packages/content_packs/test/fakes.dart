/// Fakes for the tests: a server that sends bytes in pieces, stops when it
/// is told to, and answers a range request with the rest.
library;

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:sakina_content_packs/sakina_content_packs.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

/// One request the fake server received.
final class RecordedRequest {
  const RecordedRequest(this.url, this.fromByte);
  final Uri url;
  final int? fromByte;
}

/// A server that serves [bytes] in [chunkSize] pieces.
///
/// [dropAfter] cuts the connection after that many bytes of this response,
/// which is what a phone losing signal mid-download looks like. [status]
/// overrides the answer's status; [honourRange] false mimics a server that
/// ignores `Range` and sends the whole file.
final class FakePackServer {
  FakePackServer(
    this.bytes, {
    this.chunkSize = 64,
    this.dropAfter,
    this.status,
    this.honourRange = true,
  });

  final List<int> bytes;
  final int chunkSize;
  final int? dropAfter;
  final int? status;
  final bool honourRange;

  final List<RecordedRequest> requests = <RecordedRequest>[];

  PackHttpGet get http => _get;

  Future<PackResponse> _get(Uri url, {int? fromByte}) async {
    requests.add(RecordedRequest(url, fromByte));
    final code = status ?? HttpStatus.ok;
    if (code != HttpStatus.ok && code != HttpStatus.partialContent) {
      return PackResponse(
        statusCode: code,
        body: const Stream<List<int>>.empty(),
        contentLength: 0,
      );
    }
    final start = (honourRange && fromByte != null && fromByte > 0)
        ? fromByte
        : 0;
    final slice = bytes.sublist(start);
    final partial = start > 0;
    final chunks = <List<int>>[];
    for (var i = 0; i < slice.length; i += chunkSize) {
      final end = (i + chunkSize < slice.length) ? i + chunkSize : slice.length;
      chunks.add(slice.sublist(i, end));
    }
    var sent = 0;
    Stream<List<int>> body() async* {
      for (final chunk in chunks) {
        if (dropAfter != null && sent + chunk.length > dropAfter!) {
          final take = dropAfter! - sent;
          if (take > 0) yield chunk.sublist(0, take);
          throw const SocketException('the phone lost the network');
        }
        sent += chunk.length;
        yield chunk;
      }
    }

    return PackResponse(
      statusCode: partial ? HttpStatus.partialContent : HttpStatus.ok,
      contentLength: partial ? slice.length : bytes.length,
      contentRangeStart: partial ? start : null,
      contentRangeTotal: partial ? bytes.length : null,
      body: body(),
    );
  }
}

/// A catalog fetch that returns a fixed document, or throws.
final class FakeCatalog {
  FakeCatalog(this.body, {this.error});

  final String body;
  final Object? error;
  int calls = 0;

  Future<String> fetch(Uri url) async {
    calls++;
    if (error != null) throw error!;
    return body;
  }
}

/// A small SQLite database with the tafsir schema, for the reader tests.
void tafsirDatabase(
  String path, {
  required List<(String, String, Map<(int, int), String>)> editions,
}) {
  final db = sqlite3.open(path);
  db.execute('''
    CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT NOT NULL);
    CREATE TABLE edition(
      id TEXT PRIMARY KEY, name_ar TEXT NOT NULL, author_ar TEXT,
      source TEXT, licence TEXT, sort_order INTEGER NOT NULL DEFAULT 0);
    CREATE TABLE tafsir(
      edition_id TEXT NOT NULL, sura INTEGER NOT NULL, aya INTEGER NOT NULL,
      text TEXT NOT NULL, PRIMARY KEY(edition_id, sura, aya)) WITHOUT ROWID;
  ''');
  db.execute("INSERT INTO meta(k, v) VALUES ('schema', '1')");
  for (final (id, name, ayat) in editions) {
    db.execute(
      'INSERT INTO edition(id, name_ar, author_ar) VALUES (?,?,?)',
      <Object?>[id, name, 'مؤلف $name'],
    );
    for (final entry in ayat.entries) {
      db.execute(
        'INSERT INTO tafsir(edition_id, sura, aya, text) VALUES (?,?,?,?)',
        <Object?>[id, entry.key.$1, entry.key.$2, entry.value],
      );
    }
  }
  db.dispose();
}

/// gzip of [bytes], for a pack the store has to unpack.
List<int> gzipped(List<int> bytes) => gzip.encode(Uint8List.fromList(bytes));

/// A digest for a byte list, so a test can name the right sha256.
String sha256OfBytes(List<int> bytes) {
  final directory = Directory.systemTemp.createTempSync('sha');
  final file = File('${directory.path}/blob')..writeAsBytesSync(bytes);
  try {
    return sha256Sync(file);
  } finally {
    directory.deleteSync(recursive: true);
  }
}

/// Points the SQLite bindings at the library this machine actually has.
///
/// The package looks for `libsqlite3.so`, and a machine without the
/// development symlink has only `libsqlite3.so.0`. On a phone the bindings
/// come from sqlite3_flutter_libs; this is only for the tests.
void useSystemSqlite() {
  open.overrideFor(OperatingSystem.linux, () {
    for (final name in <String>['libsqlite3.so', 'libsqlite3.so.0']) {
      try {
        return DynamicLibrary.open(name);
      } on ArgumentError {
        continue;
      }
    }
    throw StateError('no libsqlite3 on this machine');
  });
}

/// A temporary directory that is removed when the test ends.
Directory tempDirectory(String prefix) =>
    Directory.systemTemp.createTempSync('sakina-$prefix');
