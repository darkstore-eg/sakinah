import 'package:sakina_core/core.dart';
import 'package:sakina_update/update.dart';
import 'package:test/test.dart';

/// Test double proving the interfaces are implementable as declared.
final class _FakeChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

void main() {
  test('unknown info neither forces nor offers an update', () {
    const info = UpdateInfo.unknown();
    expect(info.mustUpdate, isFalse);
    expect(info.canUpdate, isFalse);
  });

  test('required update implies canUpdate', () {
    const info = UpdateInfo(availability: UpdateAvailability.updateRequired);
    expect(info.mustUpdate, isTrue);
    expect(info.canUpdate, isTrue);
  });

  test('UpdateChecker interface is implementable', () async {
    final result = await _FakeChecker().check(
      platform: UpdatePlatform.android,
      currentVersion: '1.0.0',
      currentVersionCode: 1,
    );
    expect(result.isSuccess, isTrue);
  });
}
