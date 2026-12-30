import 'package:sakina_update/sakina_update.dart';
import 'package:test/test.dart';

/// Acceptance cases adopted from the PHASE 00 review patch (#803),
/// decided as reference criteria in #814: SemVer 2.0.0 precedence plus
/// malformed-manifest handling. 20 version cases + 10 bad manifests.
const versionCases = <(String, String, String, UpdateAvailability)>[
  ('1.0.0', '1.0.0', '1.0.0', UpdateAvailability.upToDate),
  ('2.0.0', '1.0.0', '1.0.0', UpdateAvailability.upToDate),
  ('1.2.0', '1.10.0', '1.2.0', UpdateAvailability.updateAvailable),
  ('1.1.9', '1.10.0', '1.2.0', UpdateAvailability.updateRequired),
  ('1.0.0+1', '1.0.0+999', '1.0.0', UpdateAvailability.upToDate),
  ('1.0.0+exp.sha.5114f85', '1.0.0', '1.0.0', UpdateAvailability.upToDate),
  ('1.0.0-rc.1', '1.0.0', '0.9.0', UpdateAvailability.updateAvailable),
  ('1.0.0-alpha', '1.0.0-alpha.1', '0.9.0', UpdateAvailability.updateAvailable),
  (
    '1.0.0-alpha.1',
    '1.0.0-alpha.beta',
    '0.9.0',
    UpdateAvailability.updateAvailable,
  ),
  (
    '1.0.0-beta.2',
    '1.0.0-beta.11',
    '0.9.0',
    UpdateAvailability.updateAvailable,
  ),
  ('1.0.0-rc.1', '1.0.0', '1.0.0', UpdateAvailability.updateRequired),
  ('99999999999999999999.0.0', '1.0.0', '1.0.0', UpdateAvailability.upToDate),
  ('', '1.0.0', '1.0.0', UpdateAvailability.unknown),
  ('1.0', '1.0.0', '1.0.0', UpdateAvailability.unknown),
  ('01.0.0', '1.0.0', '1.0.0', UpdateAvailability.unknown),
  ('1.0.0-01', '1.0.0', '1.0.0', UpdateAvailability.unknown),
  ('1.0.0+', '1.0.0', '1.0.0', UpdateAvailability.unknown),
  (' 1.0.0', '1.0.0', '1.0.0', UpdateAvailability.unknown),
  ('1.0.0\n', '1.0.0', '1.0.0', UpdateAvailability.unknown),
  ('1.0.0', '1.0.0', '2.0.0', UpdateAvailability.unknown),
];

const badManifests = [
  '',
  'x',
  '[]',
  'null',
  '{}',
  '{"latest":"1.0.0"}',
  '{"minimum":"1.0.0"}',
  '{"latest":1,"minimum":"1.0.0"}',
  '{"latest":null,"minimum":null}',
  '{"latest":"1.0.0","minimum":"1.0.0"',
];

void main() {
  const policy = UpdatePolicy();

  for (final (current, latest, minimum, expected) in versionCases) {
    test('$current vs latest $latest (min $minimum) -> $expected', () {
      expect(
        policy.decide(
          currentVersion: current,
          latestVersion: latest,
          minimumSupportedVersion: minimum,
        ),
        expected,
      );
      expect(
        policy.decideFromManifest(
          currentVersion: current,
          manifestJson: '{"latest":"$latest","minimum":"$minimum"}',
        ),
        expected,
      );
    });
  }

  test('build metadata round-trips and distinguishes identity', () {
    final v = SemanticVersion.tryParse('1.0.0-rc.1+build.5')!;
    expect(v.toString(), '1.0.0-rc.1+build.5');
    expect(v.build, 'build.5');
    final plain = SemanticVersion.tryParse('1.0.0')!;
    final built = SemanticVersion.tryParse('1.0.0+1')!;
    expect(built == plain, isFalse);
    expect(built.compareTo(plain), 0);
  });

  for (final manifest in badManifests) {
    test('bad manifest is unknown: $manifest', () {
      expect(
        policy.decideFromManifest(
          currentVersion: '1.0.0',
          manifestJson: manifest,
        ),
        UpdateAvailability.unknown,
      );
    });
  }
}
