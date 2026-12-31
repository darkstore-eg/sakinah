import 'dart:async';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_mobile/main.dart';
import 'package:sakina_mobile/src/update_controller.dart';
import 'package:sakina_mobile/src/update_installer.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_update/sakina_update.dart';

final downloadUrl = Uri.parse(
  'https://raw.githubusercontent.com/darkstore-eg/sakinah/main/updates/latest.json',
);
final apkUrl = Uri.parse(
  'https://github.com/darkstore-eg/sakinah/releases/download/apk-run-26/app-release.apk',
);

/// A checker that answers with whatever the test decided.
final class _StubChecker implements UpdateChecker {
  _StubChecker(this.info);

  final UpdateInfo info;

  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => Success(info);
}

/// Offline, a timeout, a body that is not JSON: the checker reports it as
/// "unknown", and the row must stay calm about it.
final class _UnknownChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

final class _ThrowingChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => throw StateError('offline');
}

/// Records what the app asked the platform to do, and emits the progress
/// the test wants to see.
final class _FakeInstaller implements UpdateInstaller {
  _FakeInstaller({this.supported = true, this.canInstall = true});

  @override
  bool supported;

  bool canInstall;
  int downloadCalls = 0;
  int installs = 0;
  int cancels = 0;
  int permissionScreens = 0;
  Uri? lastUrl;
  int? lastExpectedBytes;

  final _events = StreamController<UpdateDownload>.broadcast();

  @override
  Stream<UpdateDownload> get downloads => _events.stream;

  void emit(UpdateDownload event) => _events.add(event);

  @override
  Future<bool> canInstallPackages() async => canInstall;

  @override
  Future<bool> openInstallPermissionSettings() async {
    permissionScreens++;
    return canInstall;
  }

  @override
  Future<void> download(Uri url, {required int expectedBytes}) async {
    downloadCalls++;
    lastUrl = url;
    lastExpectedBytes = expectedBytes;
  }

  @override
  Future<bool> install() async {
    installs++;
    return true;
  }

  @override
  Future<void> cancel() async => cancels++;
}

UpdateInfo newer({
  int code = 129,
  String version = '1.1.0',
  int? size = 103924453,
}) => UpdateInfo(
  availability: UpdateAvailability.updateAvailable,
  latestVersion: version,
  latestVersionCode: code,
  releaseNotes: 'شاشة تحديث + إصلاح المواقيت',
  downloadSizeBytes: size,
  platformUrls: {UpdatePlatform.android: apkUrl},
);

UpdateController buildController({
  required UpdateChecker checker,
  UpdateInstaller? installer,
  Future<bool> Function(Uri url)? openUrl,
}) => UpdateController(
  checker: checker,
  installer: installer ?? _FakeInstaller(),
  currentVersion: '1.0.0',
  currentVersionCode: 2,
  platform: UpdatePlatform.android,
  openUrl: openUrl,
);

void main() {
  group('the update row', () {
    test('says nothing was checked until the user asks', () {
      final row = buildController(checker: _StubChecker(newer()))
          .buildRow(arabicDigits: true);
      expect(row.status, contains('لسه'));
      expect(row.actionLabel, 'تحقق');
    });

    test('a newer build offers the download, with its size', () async {
      final controller = buildController(checker: _StubChecker(newer()));
      await controller.check();

      final row = controller.buildRow(arabicDigits: true);
      expect(row.status, contains('1.1.0'));
      expect(row.status, contains('نزّلها'));
      expect(row.detail, contains('٩٩ ميجا'));
      expect(row.actionLabel, 'نزّل التحديث');
    });

    test('the running build being the newest says so', () async {
      final controller = buildController(
        checker: _StubChecker(
          const UpdateInfo(
            availability: UpdateAvailability.upToDate,
            latestVersion: '1.0.0',
          ),
        ),
      );
      await controller.check();
      final row = controller.buildRow(arabicDigits: true);
      expect(row.status, contains('آخر نسخة'));
      expect(row.actionLabel, 'تحقق');
    });

    test('no network is a quiet sentence, not an error', () async {
      for (final checker in <UpdateChecker>[
        _UnknownChecker(),
        _ThrowingChecker(),
      ]) {
        final controller = buildController(checker: checker);
        await controller.check();
        final row = controller.buildRow(arabicDigits: true);
        expect(row.status, 'مش قادر أتحقق دلوقتي');
        expect(row.actionLabel, 'جرّب تاني');
      }
    });

    test('the download shows progress, then offers the install', () async {
      final installer = _FakeInstaller();
      final controller = buildController(
        checker: _StubChecker(newer()),
        installer: installer,
      );
      await controller.check();
      await controller.downloadUpdate();

      expect(installer.downloadCalls, 1);
      expect(installer.lastUrl, apkUrl);
      expect(installer.lastExpectedBytes, 103924453);

      installer.emit(
        const UpdateDownload(
          status: UpdateDownloadStatus.running,
          received: 50,
          total: 200,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      final downloading = controller.buildRow(arabicDigits: true);
      expect(downloading.status, contains('٢٥٪'));
      expect(downloading.progress, 0.25);

      installer.emit(
        const UpdateDownload(
          status: UpdateDownloadStatus.done,
          received: 200,
          total: 200,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      final ready = controller.buildRow(arabicDigits: true);
      expect(ready.actionLabel, 'ثبّت');
    });

    test('a short download says so and offers another try', () async {
      final installer = _FakeInstaller();
      final controller = buildController(
        checker: _StubChecker(newer()),
        installer: installer,
      );
      await controller.check();
      await controller.downloadUpdate();

      installer.emit(
        const UpdateDownload(
          status: UpdateDownloadStatus.failed,
          message: 'التنزيل مش كامل، جرّب تاني',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final row = controller.buildRow(arabicDigits: true);
      expect(row.status, 'التنزيل مش كامل، جرّب تاني');
      expect(row.actionLabel, 'جرّب تاني');
    });

    test('an install Android refuses asks for the permission first', () async {
      final installer = _FakeInstaller(canInstall: false);
      final controller = buildController(
        checker: _StubChecker(newer()),
        installer: installer,
      );
      await controller.check();
      await controller.downloadUpdate();

      await controller.installUpdate();
      expect(installer.installs, 0);
      expect(controller.buildRow(arabicDigits: true).actionLabel, 'اسمح');

      // The user allowed it on the system screen.
      installer.canInstall = true;
      await controller.allowInstall();
      expect(installer.permissionScreens, 1);
      expect(controller.buildRow(arabicDigits: true).actionLabel, 'ثبّت');
    });

    test('a platform that cannot install opens the link instead', () async {
      final installer = _FakeInstaller(supported: false);
      final opened = <Uri>[];
      final controller = buildController(
        checker: _StubChecker(newer()),
        installer: installer,
        openUrl: (url) async {
          opened.add(url);
          return true;
        },
      );
      await controller.check();
      expect(
        controller.buildRow(arabicDigits: true).actionLabel,
        'افتح لينك التحميل',
      );

      await controller.downloadUpdate();
      expect(opened, [apkUrl]);
      expect(installer.downloadCalls, 0);
    });
  });

  testWidgets('the settings row checks when it is asked, not at launch', (
    tester,
  ) async {
    // The settings screen is a long list and a lazy ListView only builds
    // what fits: a short viewport would leave the update row unbuilt.
    tester.view.physicalSize = const Size(1200, 14000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _StubChecker(newer()),
        settingsStore: MemorySettingsStore(),
        versionName: '1.0.0',
        versionCode: 2,
        now: () => DateTime(2026, 12, 30, 12),
      ),
    );
    for (var frame = 0; frame < 200; frame++) {
      if (tester.any(find.text('مواقيت اليوم'))) break;
      await tester.pump(const Duration(milliseconds: 50));
    }

    // Nothing was checked while the app opened.
    expect(find.textContaining('فيه نسخة أحدث'), findsNothing);

    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    expect(find.text('تحديث التطبيق'), findsOneWidget);
    expect(find.textContaining('لسه'), findsOneWidget);

    await tester.tap(find.text('تحقق'));
    await tester.pumpAndSettle();
    expect(find.textContaining('فيه نسخة أحدث (1.1.0)'), findsOneWidget);
    expect(find.textContaining('٩٩ ميجا'), findsOneWidget);
  });
}
