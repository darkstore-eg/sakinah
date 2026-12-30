import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Where the app reads the release manifest from.
///
/// A file in this repository, served by raw.githubusercontent: public,
/// HTTPS, no login and no API quota. `.github/workflows/build-apk.yml`
/// rewrites it in the same run that publishes the APK, so it cannot go
/// stale. The fields and the publishing rule are in `docs/UPDATE.md`.
///
/// Not `releases/latest/download/latest.json`: this repo publishes two
/// families of release (`apk-run-*` and `aab-run-*`), and `latest` returns
/// whichever came last. One AAB release would make that URL 404 and the app
/// would go quiet with nobody noticing. A file on main is always there.
const String updateManifestUrl = String.fromEnvironment(
  'SAKINA_UPDATE_MANIFEST',
  defaultValue: 'https://raw.githubusercontent.com/darkstore-eg/sakinah/main/updates/latest.json',
);

/// Reads the manifest over HTTPS with `dart:io`, bounded in both time and
/// size.
///
/// Every failure returns null — offline, DNS, TLS, a timeout, a non-200
/// answer, a body too large, bytes that are not UTF-8. No exception leaves
/// this class, because the caller reads null as "no update known".
final class HttpManifestFetcher {
  HttpManifestFetcher({this.timeout = const Duration(seconds: 5)});

  final Duration timeout;

  /// A manifest is a few hundred bytes; anything this large is not one.
  static const int maxBytes = 64 * 1024;

  Future<String?> call(Uri url) async {
    if (!url.isScheme('https')) return null;
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(url).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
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
