import 'package:sakina_update/update.dart';
import 'package:test/test.dart';

/// The boundaries the update decision turns on: the same version, a patch
/// bump, and a rollover (a component that carries into the next position,
/// where comparing text instead of numbers goes wrong).
const policy = UpdatePolicy();

/// [min] defaults to a version older than any case here: defaulting it to
/// [current] would make "current is newer than latest" look like a broken
/// manifest (minimum above latest) instead of an up-to-date build.
UpdateAvailability decide(String current, String latest, {String? min}) =>
    policy.decide(
      currentVersion: current,
      latestVersion: latest,
      minimumSupportedVersion: min ?? '0.0.1',
    );

String manifestFor(String latest, int code) =>
    '{"schema":1,"latest_version":"$latest","latest_version_code":$code,'
    '"minimum_supported_version":"0.0.1",'
    '"download_url":"https://example.test/app.apk"}';

Future<UpdateInfo> checkCode({
  required int currentCode,
  required int latestCode,
}) async {
  final checker = ManifestUpdateChecker(
    manifestUrl: Uri.parse('https://example.test/latest.json'),
    fetch: (_) async => manifestFor('1.0.0', latestCode),
  );
  final result = await checker.check(
    platform: UpdatePlatform.android,
    currentVersion: '1.0.0',
    currentVersionCode: currentCode,
  );
  return result.fold<UpdateInfo>(
    onSuccess: (info) => info,
    onFailure: (_) => const UpdateInfo.unknown(),
  );
}

void main() {
  group('version names', () {
    test('the same version is up to date', () {
      expect(decide('1.0.0', '1.0.0'), UpdateAvailability.upToDate);
      expect(decide('1.4.12', '1.4.12'), UpdateAvailability.upToDate);
    });

    test('a patch bump is an update', () {
      expect(decide('1.0.0', '1.0.1'), UpdateAvailability.updateAvailable);
      expect(decide('1.0.1', '1.0.0'), UpdateAvailability.upToDate);
    });

    test('a minor bump is an update', () {
      expect(decide('1.0.9', '1.1.0'), UpdateAvailability.updateAvailable);
    });

    test('a patch rollover compares as numbers, not as text', () {
      // As text, "1.0.9" > "1.0.10"; as versions it is older.
      expect(decide('1.0.9', '1.0.10'), UpdateAvailability.updateAvailable);
      expect(decide('1.0.10', '1.0.9'), UpdateAvailability.upToDate);
    });

    test('a minor rollover compares as numbers, not as text', () {
      expect(decide('1.9.9', '1.10.0'), UpdateAvailability.updateAvailable);
      expect(decide('1.10.0', '1.9.9'), UpdateAvailability.upToDate);
    });

    test('a major rollover compares as numbers, not as text', () {
      expect(decide('9.0.0', '10.0.0'), UpdateAvailability.updateAvailable);
      expect(decide('10.0.0', '9.9.9'), UpdateAvailability.upToDate);
    });

    test('a pre-release is older than its release', () {
      expect(
        decide('1.1.0-beta.1', '1.1.0'),
        UpdateAvailability.updateAvailable,
      );
      expect(decide('1.1.0', '1.1.0-beta.1'), UpdateAvailability.upToDate);
    });

    test('a component too large for 64 bits still compares', () {
      expect(
        decide('99999999999999999999.0.0', '1.0.0'),
        UpdateAvailability.upToDate,
      );
    });

    test('a version name this build cannot parse is unknown', () {
      expect(decide('1.0', '1.0.1'), UpdateAvailability.unknown);
      expect(decide('1.0.0', 'v1.0.1'), UpdateAvailability.unknown);
    });
  });

  group('version codes', () {
    test('the same code offers nothing', () async {
      final info = await checkCode(currentCode: 7, latestCode: 7);
      expect(info.availability, UpdateAvailability.upToDate);
    });

    test('the next code offers the update', () async {
      final info = await checkCode(currentCode: 7, latestCode: 8);
      expect(info.availability, UpdateAvailability.updateAvailable);
    });

    test('a code rollover compares as numbers, not as text', () async {
      // As text "9" > "10", which would hide a real update.
      final info = await checkCode(currentCode: 9, latestCode: 10);
      expect(info.availability, UpdateAvailability.updateAvailable);
    });

    test('a wider code rollover compares as numbers', () async {
      final info = await checkCode(currentCode: 99, latestCode: 100);
      expect(info.availability, UpdateAvailability.updateAvailable);
    });

    test('a lower code is never offered as an update', () async {
      final info = await checkCode(currentCode: 100, latestCode: 99);
      expect(info.availability, UpdateAvailability.upToDate);
    });
  });
}
