import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Where the app reads its remote config from.
///
/// One small JSON file on a CDN, over HTTPS, with no login and no API
/// quota. The fields and the publishing rule are in `docs/REMOTE_CONFIG.md`.
/// A `--dart-define` can point a build at another file (a staging one, or a
/// test server) without touching code.
const String remoteConfigUrl = String.fromEnvironment(
  'SAKINA_REMOTE_CONFIG',
  defaultValue: 'https://bixel-studio.pages.dev/app/config.json',
);

/// Reads the config file over HTTPS with `dart:io`, bounded in both time
/// and size.
///
/// Every failure returns null — offline, DNS, TLS, a timeout, a non-200
/// answer, a body too large, bytes that are not UTF-8. No exception leaves
/// this class: the caller reads null as "no answer", keeps its cache and
/// carries on.
final class HttpRemoteConfigFetcher {
  HttpRemoteConfigFetcher({this.timeout = const Duration(seconds: 5)});

  final Duration timeout;

  /// The config file is a few kilobytes at most; anything this large is not
  /// one, and a prayer app must not spend a data plan on it.
  static const int maxBytes = 128 * 1024;

  Future<String?> call(Uri url) async {
    if (!url.isScheme('https') || url.host.isEmpty) return null;
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(url).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      // A stale CDN copy is the whole point of having a cache, but asking
      // for the fresh one when we do ask keeps a changed file from waiting
      // out its TTL.
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) return null;
      final bytes = <int>[];
      await for (final chunk in response.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > maxBytes) return null;
      }
      return utf8.decode(bytes);
    } catch (_) {
      // Includes SocketException, HandshakeException, TimeoutException,
      // FormatException from a body that is not UTF-8, and HttpException.
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
