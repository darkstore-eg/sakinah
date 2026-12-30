// عقد sakina_update — يُنسخ إلى packages/update/test/ عندما تُنشأ الحزمة.
//
// الأسماء هنا مطابقة لما سُلِّم فعلًا في STEP 2 (UpdateAvailability /
// UpdateChecker / UpdateLauncher / decideFromManifest)، لا لأسماء العقد
// الأولية في seq 801 (UpdateSeverity / UpdateGateway)، لأن العقد وصف
// السلوك والحزم سمّت الأنواع. نفس الحالات الأربع، بنفس التوقعات.
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_update/sakina_update.dart';
import 'package:test/test.dart';

const _policy = UpdatePolicy();

void main() {
  group('UpdatePolicy.decide', () {
    test('no manifest data means unknown', () {
      expect(
        _policy.decide(
          currentVersion: '1.0.0',
          latestVersion: null,
          minimumSupportedVersion: null,
        ),
        UpdateAvailability.unknown,
      );
    });

    test('same version means up to date', () {
      expect(
        _policy.decide(
          currentVersion: '1.0.0',
          latestVersion: '1.0.0',
          minimumSupportedVersion: '1.0.0',
        ),
        UpdateAvailability.upToDate,
      );
    });

    test('newer latest means optional', () {
      expect(
        _policy.decide(
          currentVersion: '1.0.0',
          latestVersion: '1.2.0',
          minimumSupportedVersion: '1.0.0',
        ),
        UpdateAvailability.updateAvailable,
      );
    });

    test('below the minimum means required', () {
      expect(
        _policy.decide(
          currentVersion: '0.9.0',
          latestVersion: '2.0.0',
          minimumSupportedVersion: '1.0.0',
        ),
        UpdateAvailability.updateRequired,
      );
    });
  });

  group('UpdatePolicy.decideFromManifest', () {
    test('reads latest and minimum from the manifest', () {
      expect(
        _policy.decideFromManifest(
          currentVersion: '1.0.0',
          manifestJson: '{"latest":"1.2.0","minimum":"1.0.0"}',
        ),
        UpdateAvailability.updateAvailable,
      );
    });

    test('bad manifest is unknown, never a forced update', () {
      expect(
        _policy.decideFromManifest(
          currentVersion: '1.0.0',
          manifestJson: 'not json',
        ),
        UpdateAvailability.unknown,
      );
    });
  });

  group('UpdateChecker', () {
    test('is an interface that can be implemented', () async {
      const UpdateChecker checker = _StubChecker();
      final result = await checker.check(
        platform: UpdatePlatform.android,
        currentVersion: '1.0.0',
        currentVersionCode: 1,
      );
      expect(result.isSuccess, isTrue);
      expect(
        result.fold<UpdateAvailability?>(
          onSuccess: (info) => info.availability,
          onFailure: (_) => null,
        ),
        UpdateAvailability.unknown,
      );
    });
  });

  group('UpdateLauncher', () {
    test('is an interface that can be implemented', () async {
      const UpdateLauncher launcher = _StubLauncher();
      final opened = await launcher.openUpdatePage(
        platform: UpdatePlatform.web,
        info: const UpdateInfo.unknown(),
      );
      expect(
        opened.fold<bool>(onSuccess: (value) => value, onFailure: (_) => false),
        isFalse,
      );
    });
  });
}

final class _StubChecker implements UpdateChecker {
  const _StubChecker();

  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

final class _StubLauncher implements UpdateLauncher {
  const _StubLauncher();

  @override
  Future<Result<bool>> openUpdatePage({
    required UpdatePlatform platform,
    required UpdateInfo info,
  }) async => const Success(false);
}
