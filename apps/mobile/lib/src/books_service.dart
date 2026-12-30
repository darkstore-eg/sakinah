import 'dart:convert';
import 'dart:io';

import 'package:sakina_books_search/sakina_books_search.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

/// Where the books search service lives, compiled into the build.
///
/// Empty by default, and empty means the build has no books section: the
/// tab is not offered at all. A tab that opens a service which is not there
/// is worse than no tab. The address is set at build time
/// (`--dart-define=SAKINA_BOOKS_URL=…`) or, on a build that needs it,
/// through the advanced row in settings, which stores it and makes the tab
/// appear without a restart.
const String kBooksServiceUrl = String.fromEnvironment(
  'SAKINA_BOOKS_URL',
  defaultValue: '',
);

/// The address this run should use: what the settings hold, else what the
/// build compiled in, else nothing.
String resolveBooksServiceUrl(AppSettings settings) {
  final stored = settings.booksServiceUrl.trim();
  if (stored.isNotEmpty) return stored;
  return kBooksServiceUrl.trim();
}

/// Reads the search endpoint over HTTPS with `dart:io`, bounded in both time
/// and size, and hands back the status, the body and `Retry-After`.
///
/// A connection that never opens, a TLS failure or a body that never
/// finishes throws; [BooksSearchClient] turns every one of those into the
/// same "محتاج نت" message, so nothing here has to classify them.
final class HttpBooksGetter {
  const HttpBooksGetter({this.maxBytes = 512 * 1024});

  /// Five passages of a few hundred characters each: this is generous.
  final int maxBytes;

  Future<BooksHttpAnswer> call(Uri url, Duration timeout) async {
    if (!url.isScheme('https')) {
      throw const FormatException('the books service must be https');
    }
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(url).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(timeout);
      final retryAfter = int.tryParse(
        response.headers.value(HttpHeaders.retryAfterHeader) ?? '',
      );
      final bytes = <int>[];
      await for (final chunk in response.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > maxBytes) {
          throw const HttpException('answer larger than a search answer');
        }
      }
      return BooksHttpAnswer(
        statusCode: response.statusCode,
        body: utf8.decode(bytes, allowMalformed: true),
        retryAfterSeconds: retryAfter,
      );
    } finally {
      client.close(force: true);
    }
  }
}

/// Answers one question before a search is sent: is there a connection at
/// all? A name lookup for the service host is the cheapest honest check, and
/// a failure here means the request is never made, so an offline tap leaves
/// the phone quiet instead of waiting out a ten-second timeout.
final class DnsNetworkProbe {
  const DnsNetworkProbe({this.timeout = const Duration(seconds: 3)});

  final Duration timeout;

  Future<bool> call(Uri url) async {
    final host = url.host;
    if (host.isEmpty) return false;
    try {
      final addresses = await InternetAddress.lookup(host).timeout(timeout);
      return addresses.isNotEmpty;
    } on Object {
      return false;
    }
  }
}

/// Posts one JSON body to the answer service and hands back the status and
/// the body.
///
/// The User-Agent is not decoration: the service sits behind Cloudflare,
/// which answers an unfamiliar client with a 403 (error 1010) before the
/// request ever reaches the worker. A plain `dart:io` client sends
/// `Dart/3.x (dart:io)` and gets exactly that.
final class HttpAnswerPost {
  const HttpAnswerPost({this.maxBytes = 256 * 1024});

  final int maxBytes;

  Future<AnswerHttpAnswer> call(
    Uri url,
    Map<String, String> headers,
    String body,
    Duration timeout,
  ) async {
    if (!url.isScheme('https')) {
      throw const FormatException('the answer service must be https');
    }
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.postUrl(url).timeout(timeout);
      headers.forEach(request.headers.set);
      request.add(utf8.encode(body));
      final response = await request.close().timeout(timeout);
      final bytes = <int>[];
      await for (final chunk in response.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > maxBytes) {
          throw const HttpException('answer larger than an answer');
        }
      }
      return AnswerHttpAnswer(
        statusCode: response.statusCode,
        body: utf8.decode(bytes, allowMalformed: true),
      );
    } finally {
      client.close(force: true);
    }
  }
}
