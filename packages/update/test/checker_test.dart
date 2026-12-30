import 'dart:async';

import 'package:sakina_core/core.dart';
import 'package:sakina_update/update.dart';
import 'package:test/test.dart';

final manifestUri = Uri.parse('https://example.test/updates/latest.json');

String manifest({
  String latest = '1.1.0',
  String minimum = '1.0.0',
  int? code = 2,
  String url = 'https://example.test/app-release.apk',
  String changelog = 'الجديد',
}) =>
    '{"schema":1,"latest_version":"$latest",'
    '"latest_version_code":${code ?? 'null'},'
    '"minimum_supported_version":"$minimum",'
    '"download_url":"$url","changelog":"$changelog"}';

ManifestUpdateChecker checkerFor(
  ManifestFetcher fetch, {
  Duration timeout = const Duration(seconds: 1),
  Uri? url,
}) => ManifestUpdateChecker(
  manifestUrl: url ?? manifestUri,
  fetch: fetch,
  timeout: timeout,
);

Future<UpdateInfo> run(
  UpdateChecker checker, {
  String version = '1.0.0',
  int code = 1,
}) async {
  final result = await checker.check(
    platform: UpdatePlatform.android,
    currentVersion: version,
    currentVersionCode: code,
  );
  expect(result.isSuccess, isTrue, reason: 'the check never fails the app');
  return result.fold<UpdateInfo>(
    onSuccess: (info) => info,
    onFailure: (_) => const UpdateInfo.unknown(),
  );
}

void main() {
  group('ManifestUpdateChecker with a good manifest', () {
    test('reports the newer build, its notes and its download link', () async {
      final info = await run(checkerFor((_) async => manifest()));
      expect(info.availability, UpdateAvailability.updateAvailable);
      expect(info.latestVersion, '1.1.0');
      expect(info.latestVersionCode, 2);
      expect(info.releaseNotes, 'الجديد');
      expect(
        info.platformUrls[UpdatePlatform.android].toString(),
        'https://example.test/app-release.apk',
      );
      expect(info.canUpdate, isTrue);
    });

    test('the same build is up to date', () async {
      final info = await run(
        checkerFor((_) async => manifest()),
        version: '1.1.0',
        code: 2,
      );
      expect(info.availability, UpdateAvailability.upToDate);
      expect(info.canUpdate, isFalse);
      expect(info.platformUrls, isEmpty);
    });

    test(
      'below the minimum supported version the update is required',
      () async {
        final info = await run(
          checkerFor((_) async => manifest(latest: '2.0.0', minimum: '1.5.0')),
          version: '1.0.0',
        );
        expect(info.availability, UpdateAvailability.updateRequired);
        expect(info.mustUpdate, isTrue);
      },
    );

    test('a bumped version code alone is enough', () async {
      final info = await run(
        checkerFor((_) async => manifest(latest: '1.0.0', code: 2)),
        version: '1.0.0',
        code: 1,
      );
      expect(info.availability, UpdateAvailability.updateAvailable);
    });
  });

  group('nothing usable means no update known, never an error', () {
    test('offline: the fetcher throws', () async {
      final info = await run(
        checkerFor((_) async => throw const SocketLikeError()),
      );
      expect(info.availability, UpdateAvailability.unknown);
    });

    test('offline: the fetcher returns null', () async {
      final info = await run(checkerFor((_) async => null));
      expect(info.availability, UpdateAvailability.unknown);
    });

    test('a fetch that never answers times out', () async {
      final pending = Completer<String?>();
      final info = await run(
        checkerFor(
          (_) => pending.future,
          timeout: const Duration(milliseconds: 20),
        ),
      );
      expect(info.availability, UpdateAvailability.unknown);
    });

    test('an empty body is unknown', () async {
      final info = await run(checkerFor((_) async => ''));
      expect(info.availability, UpdateAvailability.unknown);
    });

    test('malformed JSON is unknown', () async {
      for (final body in ['not json', '[]', '{}', '{"latest":"1.1.0"']) {
        final info = await run(checkerFor((_) async => body));
        expect(info.availability, UpdateAvailability.unknown, reason: body);
      }
    });

    test('a newer schema is unknown', () async {
      final info = await run(
        checkerFor(
          (_) async =>
              '{"schema":2,"latest_version":"9.0.0",'
              '"minimum_supported_version":"1.0.0"}',
        ),
      );
      expect(info.availability, UpdateAvailability.unknown);
    });

    test('a manifest with no download link is unknown', () async {
      final info = await run(
        checkerFor(
          (_) async =>
              '{"latest_version":"1.1.0",'
              '"minimum_supported_version":"1.0.0"}',
        ),
      );
      expect(info.availability, UpdateAvailability.unknown);
    });

    test('a manifest URL that is not HTTPS is never fetched', () async {
      var fetched = false;
      final info = await run(
        checkerFor((_) async {
          fetched = true;
          return manifest();
        }, url: Uri.parse('http://example.test/latest.json')),
      );
      expect(fetched, isFalse);
      expect(info.availability, UpdateAvailability.unknown);
    });
  });
}

/// Stands in for a socket error: the checker must treat any throw the same.
final class SocketLikeError implements Exception {
  const SocketLikeError();
}
