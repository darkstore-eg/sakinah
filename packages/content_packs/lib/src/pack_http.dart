/// The HTTP side of a download, as an interface.
///
/// A pack download is the one place the app keeps bytes that must be
/// checked, and it has to survive a dropped connection half way. That is
/// only testable if the connection can be replaced, so the downloader takes
/// a function and the app passes the real one.
library;

import 'dart:async';
import 'dart:io';

/// One answer from the server: the status, the bytes as they arrive, and
/// how big the whole file is.
final class PackResponse {
  const PackResponse({
    required this.statusCode,
    required this.body,
    this.contentLength,
    this.contentRangeStart,
    this.contentRangeTotal,
  });

  final int statusCode;
  final Stream<List<int>> body;

  /// `Content-Length` of this response, or null when the server did not
  /// say.
  final int? contentLength;

  /// For a `206`, the first byte of the whole file this chunk starts at.
  final int? contentRangeStart;

  /// For a `206`, the size of the whole file.
  final int? contentRangeTotal;

  /// The whole file's size, when the answer says: the length of a `200`, or
  /// the total of a `Content-Range`.
  int? get totalBytes => contentRangeTotal ?? contentLength;

  /// Whether the server honoured the range request. A server that ignores
  /// it answers `200` with the whole file, and the downloader must then
  /// start from zero rather than append to what it already has.
  bool get isPartial => statusCode == HttpStatus.partialContent;
}

/// Performs one GET. [fromByte] asks for the rest of the file from that
/// offset; null asks for all of it.
typedef PackHttpGet = Future<PackResponse> Function(Uri url, {int? fromByte});

/// The real one: `dart:io`, over the phone's connection.
final class HttpPackGet {
  HttpPackGet({this.timeout = const Duration(seconds: 20)});

  /// How long to wait for the server to start answering. The body itself
  /// may take as long as the file needs; a stall is caught by the app's
  /// cancel button, not by a timeout that would throw away a good download.
  final Duration timeout;

  Future<PackResponse> call(Uri url, {int? fromByte}) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(url).timeout(timeout);
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (fromByte != null && fromByte > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$fromByte-');
      }
      final response = await request.close().timeout(timeout);
      final range = _parseContentRange(
        response.headers.value(HttpHeaders.contentRangeHeader),
      );
      return PackResponse(
        statusCode: response.statusCode,
        contentLength: response.contentLength >= 0
            ? response.contentLength
            : null,
        contentRangeStart: range?.start,
        contentRangeTotal: range?.total,
        body: response,
      );
    } on Object {
      client.close(force: true);
      rethrow;
    }
  }
}

final class _Range {
  const _Range(this.start, this.total);
  final int start;
  final int? total;
}

_Range? _parseContentRange(String? header) {
  // `bytes 100-999/1000`, and `bytes 100-999/*` when the size is unknown.
  if (header == null) return null;
  final match = RegExp(r'bytes\s+(\d+)-\d+/(\d+|\*)').firstMatch(header);
  if (match == null) return null;
  final start = int.tryParse(match.group(1) ?? '');
  if (start == null) return null;
  final totalText = match.group(2) ?? '*';
  return _Range(start, totalText == '*' ? null : int.tryParse(totalText));
}
