import 'package:sakina_update/update.dart';
import 'package:test/test.dart';

/// A manifest exactly as `.github/workflows/build-apk.yml` writes it.
const goodManifest = '''
{
  "schema": 1,
  "latest_version": "1.1.0",
  "latest_version_code": 2,
  "minimum_supported_version": "1.0.0",
  "download_url": "https://github.com/darkstore-eg/sakinah/releases/download/apk-run-6/app-release.apk",
  "changelog": "شاشة تحديث + إصلاح المواقيت",
  "release_date": "2026-12-31"
}
''';

void main() {
  group('UpdateManifest.tryParse', () {
    test('reads every field of the manifest the release workflow writes', () {
      final manifest = UpdateManifest.tryParse(goodManifest);
      expect(manifest, isNotNull);
      expect(manifest!.latestVersion, '1.1.0');
      expect(manifest.latestVersionCode, 2);
      expect(manifest.minimumSupportedVersion, '1.0.0');
      expect(
        manifest.downloadUrl.toString(),
        'https://github.com/darkstore-eg/sakinah/releases/download/apk-run-6/app-release.apk',
      );
      expect(manifest.changelog, 'شاشة تحديث + إصلاح المواقيت');
      expect(manifest.releaseDate, DateTime.utc(2026, 12, 31));
    });

    test('accepts the short latest/minimum spellings', () {
      final manifest = UpdateManifest.tryParse(
        '{"latest":"1.2.0","minimum":"1.0.0"}',
      );
      expect(manifest?.latestVersion, '1.2.0');
      expect(manifest?.minimumSupportedVersion, '1.0.0');
      expect(manifest?.latestVersionCode, isNull);
      expect(manifest?.downloadUrl, isNull);
    });

    test('an empty body is not a manifest', () {
      expect(UpdateManifest.tryParse(''), isNull);
      expect(UpdateManifest.tryParse('   '), isNull);
    });

    test('malformed JSON is not a manifest', () {
      for (final body in ['x', '[]', 'null', '{', '{"latest":"1.0.0"']) {
        expect(UpdateManifest.tryParse(body), isNull, reason: body);
      }
    });

    test('a newer schema is not half-read', () {
      // This is what "a version newer than the app can parse" looks like:
      // the field names may mean something else in schema 2.
      expect(
        UpdateManifest.tryParse(
          '{"schema":2,"latest_version":"9.0.0",'
          '"minimum_supported_version":"1.0.0"}',
        ),
        isNull,
      );
      expect(
        UpdateManifest.tryParse(
          '{"schema":"1","latest_version":"1.0.0",'
          '"minimum_supported_version":"1.0.0"}',
        ),
        isNull,
      );
    });

    test('a cleartext download link is refused', () {
      final manifest = UpdateManifest.tryParse(
        '{"latest_version":"1.1.0","minimum_supported_version":"1.0.0",'
        '"download_url":"http://example.test/app.apk"}',
      );
      expect(manifest, isNull);
    });

    test('a download link with no host is refused', () {
      expect(
        UpdateManifest.tryParse(
          '{"latest_version":"1.1.0","minimum_supported_version":"1.0.0",'
          '"download_url":"https:///app.apk"}',
        ),
        isNull,
      );
    });

    test('a version code that is not a number is refused', () {
      for (final raw in ['"2"', '2.5', '-1', 'true']) {
        expect(
          UpdateManifest.tryParse(
            '{"latest_version":"1.1.0","minimum_supported_version":"1.0.0",'
            '"latest_version_code":$raw}',
          ),
          isNull,
          reason: raw,
        );
      }
    });

    test('a missing minimum supported version is refused', () {
      expect(UpdateManifest.tryParse('{"latest_version":"1.1.0"}'), isNull);
    });

    test('unknown keys are ignored', () {
      final manifest = UpdateManifest.tryParse(
        '{"latest_version":"1.1.0","minimum_supported_version":"1.0.0",'
        '"apk_sha256":"abc","notes_url":"https://example.test"}',
      );
      expect(manifest?.latestVersion, '1.1.0');
    });

    test('an unparseable release date is dropped, not fatal', () {
      final manifest = UpdateManifest.tryParse(
        '{"latest_version":"1.1.0","minimum_supported_version":"1.0.0",'
        '"release_date":"next tuesday"}',
      );
      expect(manifest, isNotNull);
      expect(manifest!.releaseDate, isNull);
    });

    test('accepts an already-decoded map', () {
      expect(
        UpdateManifest.tryParse(<String, Object?>{
          'latest_version': '1.1.0',
          'minimum_supported_version': '1.0.0',
        })?.latestVersion,
        '1.1.0',
      );
    });
  });

  group('the file per ABI', () {
    const withAbi =
        '{"schema":1,"latest_version":"1.1.0","latest_version_code":132,'
        '"minimum_supported_version":"1.0.0",'
        '"download_url":"https://example.test/Sakina-1.1.0-universal.apk",'
        '"download_size_bytes":106895729,'
        '"download_by_abi":{'
        '"arm64-v8a":{"url":"https://example.test/Sakina-1.1.0.apk",'
        '"size_bytes":66976434},'
        '"armeabi-v7a":{"url":"https://example.test/Sakina-1.1.0-armv7.apk",'
        '"size_bytes":64615456}}}';

    test('a 32-bit phone is never handed the arm64 file', () {
      final manifest = UpdateManifest.tryParse(withAbi)!;
      final asset = manifest.assetFor('armeabi-v7a')!;
      expect(asset.url.path, endsWith('Sakina-1.1.0-armv7.apk'));
      expect(asset.sizeBytes, 64615456);
    });

    test('a 64-bit phone gets its own, smaller file', () {
      final asset = UpdateManifest.tryParse(withAbi)!.assetFor('arm64-v8a')!;
      expect(asset.url.path, endsWith('Sakina-1.1.0.apk'));
      expect(asset.sizeBytes, 66976434);
    });

    test(
      'an ABI the manifest does not name falls back to the universal file',
      () {
        final asset = UpdateManifest.tryParse(withAbi)!.assetFor('x86_64')!;
        expect(asset.url.path, endsWith('Sakina-1.1.0-universal.apk'));
        expect(asset.sizeBytes, 106895729);
      },
    );

    test('an unknown ABI falls back instead of failing', () {
      final asset = UpdateManifest.tryParse(withAbi)!.assetFor(null)!;
      expect(asset.url.path, endsWith('Sakina-1.1.0-universal.apk'));
    });

    test('a manifest with no per-ABI files reads as it always did', () {
      final manifest = UpdateManifest.tryParse(
        '{"schema":1,"latest_version":"1.1.0",'
        '"minimum_supported_version":"1.0.0",'
        '"download_url":"https://example.test/app.apk"}',
      )!;
      expect(manifest.downloadByAbi, isEmpty);
      expect(manifest.assetFor('arm64-v8a')!.url.path, endsWith('app.apk'));
    });

    test('an entry that is not https is dropped, not fatal', () {
      final manifest = UpdateManifest.tryParse(
        '{"schema":1,"latest_version":"1.1.0",'
        '"minimum_supported_version":"1.0.0",'
        '"download_url":"https://example.test/app.apk",'
        '"download_by_abi":{"armv7":{"url":"http://example.test/a.apk"}}}',
      )!;
      expect(manifest.downloadByAbi, isEmpty);
      expect(manifest.assetFor('armv7')!.url.path, endsWith('app.apk'));
    });
  });
}
