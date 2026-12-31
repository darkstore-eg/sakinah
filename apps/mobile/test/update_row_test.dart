import 'dart:async';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_mobile/main.dart';
import 'package:sakina_mobile/src/update_controller.dart';
import 'package:sakina_mobile/src/update_installer.dart';
import 'package:sakina_mobile/src/update_notifier.dart';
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

  /// What the fake phone reports as its primary ABI.
  String? abiName;

  @override
  Future<String?> abi() async => abiName;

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

/// Counts every notice the app asks for, so a second one for the same
/// version shows up as a second call.
final class _CountingNotifier implements UpdateNotifier {
  final List<int> asked = <int>[];

  @override
  Future<void> downloaded({
    required String version,
    required int versionCode,
  }) async {
    asked.add(versionCode);
  }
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

    test('a newer build downloads itself, with its size', () async {
      final installer = _FakeInstaller();
      final controller = buildController(
        checker: _StubChecker(newer()),
        installer: installer,
      );
      await controller.check();
      // The download starts inside the check: let it reach the installer.
      await Future<void>.delayed(Duration.zero);

      // No second tap: the check found a build and the download started.
      expect(installer.downloadCalls, 1);
      expect(installer.lastUrl, apkUrl);
      expect(installer.lastExpectedBytes, 103924453);
      expect(controller.hasUpdate, isTrue);

      final row = controller.buildRow(arabicDigits: true);
      expect(row.status, contains('بننزّل التحديث'));
      expect(row.detail, contains('٩٩ ميجا'));
      expect(row.busy, isTrue);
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
      // The download starts inside the check: let it reach the installer.
      await Future<void>.delayed(Duration.zero);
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
        // The download starts inside the check: let it reach the installer.
        await Future<void>.delayed(Duration.zero);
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
      // The download starts inside the check: let it reach the installer.
      await Future<void>.delayed(Duration.zero);

      // The check already started it: one download, not two.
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
      // The download starts inside the check: let it reach the installer.
      await Future<void>.delayed(Duration.zero);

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
      // The download starts inside the check: let it reach the installer.
      await Future<void>.delayed(Duration.zero);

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
      // The download starts inside the check: let it reach the installer.
      await Future<void>.delayed(Duration.zero);

      // A platform with no installer gets the link straight away, without
      // waiting for a second tap that would only open the same link.
      expect(opened, [apkUrl]);
      expect(installer.downloadCalls, 0);
      expect(
        controller.buildRow(arabicDigits: true).actionLabel,
        'افتح لينك التحميل',
      );
    });
  });

  testWidgets('the settings row finds and downloads the update by itself', (
    tester,
  ) async {
    // The settings screen is a long list and a lazy ListView only builds
    // what fits: a short viewport would leave the update row unbuilt.
    tester.view.physicalSize = const Size(1200, 14000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final installer = _FakeInstaller();
    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _StubChecker(newer()),
        updateInstaller: installer,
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

    // The app looked on its own while it opened, and the download followed:
    // the person has nothing to tap to start it.
    expect(installer.downloadCalls, 1);

    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();
    expect(find.text('تحديث التطبيق'), findsOneWidget);
    expect(find.textContaining('بننزّل التحديث'), findsOneWidget);
  });

  testWidgets('a finished download raises one notice for its version', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 14000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final installer = _FakeInstaller();
    final notifier = _CountingNotifier();
    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _StubChecker(newer()),
        updateInstaller: installer,
        updateNotifier: notifier,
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

    // Nothing is announced before the file is actually on the phone.
    expect(notifier.asked, isEmpty);

    installer.emit(
      const UpdateDownload(
        status: UpdateDownloadStatus.done,
        received: 200,
        total: 200,
      ),
    );
    await tester.pumpAndSettle();
    expect(notifier.asked, [129]);

    // Progress events after the same download never ring it again.
    installer.emit(
      const UpdateDownload(
        status: UpdateDownloadStatus.done,
        received: 200,
        total: 200,
      ),
    );
    await tester.pumpAndSettle();
    expect(notifier.asked, [129]);
  });
}
