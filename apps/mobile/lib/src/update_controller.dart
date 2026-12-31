import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_update/sakina_update.dart';

import 'update_installer.dart';
import 'url_opener.dart';

/// Where the update row is in its life.
enum UpdatePhase {
  /// Nothing has been asked yet.
  idle,
  checking,
  upToDate,
  available,
  checkFailed,
  downloading,
  ready,

  /// The APK is on the phone but Android will not let this app install it
  /// until the user allows it.
  permissionNeeded,
  installFailed,
}

/// The update row: one check, one download, one install.
///
/// Nothing here runs on its own. The check happens when the user taps
/// «تحقق», which is the whole point of the row: an app that phones home on
/// every launch is exactly what the person asked us not to build.
final class UpdateController extends ChangeNotifier {
  UpdateController({
    required this.checker,
    required this.installer,
    required this.currentVersion,
    required this.currentVersionCode,
    required this.platform,
    this.openUrl,
  });

  final UpdateChecker checker;
  final UpdateInstaller installer;
  final String currentVersion;
  final int currentVersionCode;
  final UpdatePlatform platform;

  /// Opens the download link on a platform that cannot install by itself.
  final UrlOpener? openUrl;

  UpdatePhase phase = UpdatePhase.idle;
  UpdateInfo? info;
  UpdateDownload? download;
  bool _busy = false;
  StreamSubscription<UpdateDownload>? _subscription;

  /// The size the manifest published, so a short download can be caught.
  int? get expectedBytes => info?.downloadSizeBytes;

  /// True from the moment a newer build is known until it is on the phone:
  /// the settings tab shows a dot for it, so nobody has to open the row to
  /// find out.
  bool get hasUpdate => switch (phase) {
    UpdatePhase.available ||
    UpdatePhase.downloading ||
    UpdatePhase.ready ||
    UpdatePhase.permissionNeeded ||
    UpdatePhase.installFailed => true,
    UpdatePhase.idle ||
    UpdatePhase.checking ||
    UpdatePhase.upToDate ||
    UpdatePhase.checkFailed => false,
  };

  Uri? get _downloadUrl =>
      info?.platformUrls[UpdatePlatform.android] ??
      info?.platformUrls[UpdatePlatform.web];

  bool get _canInstallHere => installer.supported;

  /// Asks the manifest once. Every failure ends in «مش قادر أتحقق دلوقتي»,
  /// never an exception and never a crash.
  Future<void> check() async {
    if (_busy) return;
    _busy = true;
    phase = UpdatePhase.checking;
    notifyListeners();
    try {
      final result = await checker.check(
        platform: platform,
        currentVersion: currentVersion,
        currentVersionCode: currentVersionCode,
      );
      final value = result.fold<UpdateInfo?>(
        onSuccess: (info) => info,
        onFailure: (_) => null,
      );
      if (value == null || value.availability == UpdateAvailability.unknown) {
        info = null;
        phase = UpdatePhase.checkFailed;
        return;
      }
      info = value;
      phase = value.canUpdate ? UpdatePhase.available : UpdatePhase.upToDate;
      if (value.canUpdate) {
        // A newer build is on the server, so take it now: the person asked
        // for the download to happen on its own and to be left with only the
        // install to approve.
        unawaited(downloadUpdate());
      }
    } on Object {
      info = null;
      phase = UpdatePhase.checkFailed;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Downloads the APK into the app's own files, with progress.
  ///
  /// On a platform that cannot install (iOS, web) this opens the download
  /// link instead: there is nothing to hand to a system installer there.
  Future<void> downloadUpdate() async {
    final url = _downloadUrl;
    if (url == null) return;
    // Which file: the one the manifest names for this phone's ABI, or the
    // universal one. A 32-bit phone cannot install the arm64 build, so this
    // is not an optimisation that can be skipped.
    final asset = info?.assetFor(await installer.abi());
    if (!_canInstallHere) {
      final open = openUrl;
      if (open != null && await open(url)) return;
      phase = UpdatePhase.checkFailed;
      notifyListeners();
      return;
    }
    download = const UpdateDownload(status: UpdateDownloadStatus.running);
    phase = UpdatePhase.downloading;
    notifyListeners();

    await _subscription?.cancel();
    _subscription = installer.downloads.listen(_onProgress);
    try {
      await installer.download(
        asset?.url ?? url,
        expectedBytes: asset?.sizeBytes ?? expectedBytes ?? 0,
      );
    } on Object {
      await _subscription?.cancel();
      _subscription = null;
      download = const UpdateDownload(
        status: UpdateDownloadStatus.failed,
        message: 'مش قادر أنزّل التحديث دلوقتي',
      );
      phase = UpdatePhase.checkFailed;
      notifyListeners();
    }
  }

  void _onProgress(UpdateDownload event) {
    download = event;
    switch (event.status) {
      case UpdateDownloadStatus.running:
        phase = UpdatePhase.downloading;
      case UpdateDownloadStatus.done:
        phase = UpdatePhase.ready;
        unawaited(_subscription?.cancel());
        _subscription = null;
      case UpdateDownloadStatus.failed:
        // The platform already deleted the partial file.
        phase = UpdatePhase.checkFailed;
        unawaited(_subscription?.cancel());
        _subscription = null;
    }
    notifyListeners();
  }

  /// Stops a running download. The partial file is deleted by the platform.
  Future<void> cancelDownload() async {
    await installer.cancel();
    await _subscription?.cancel();
    _subscription = null;
    download = null;
    phase = UpdatePhase.available;
    notifyListeners();
  }

  /// Hands the downloaded APK to the system installer.
  ///
  /// Android refuses an install from an app that has not been allowed to
  /// install apps, so that case is checked first and the row offers the
  /// system screen instead of a button that does nothing.
  Future<void> installUpdate() async {
    if (!await installer.canInstallPackages()) {
      phase = UpdatePhase.permissionNeeded;
      notifyListeners();
      return;
    }
    final started = await installer.install();
    if (!started) {
      phase = UpdatePhase.installFailed;
      notifyListeners();
    }
  }

  /// Opens the "install unknown apps" screen, then reports where that left
  /// things.
  Future<void> allowInstall() async {
    final allowed = await installer.openInstallPermissionSettings();
    phase = allowed ? UpdatePhase.ready : UpdatePhase.permissionNeeded;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  /// The row the settings screen shows. One place builds the copy, so the
  /// button and the sentence under it can never disagree.
  UpdateRow buildRow({required bool arabicDigits}) {
    String n(int value) => arabicDigits
        ? value.toString().split('').map((d) {
            const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
            return arabic[int.parse(d)];
          }).join()
        : value.toString();

    final version = info?.latestVersion;
    final size = _sizeLabel(info?.downloadSizeBytes, n);
    switch (phase) {
      case UpdatePhase.idle:
        return UpdateRow(
          status: 'آخر فحص: لسه. الفحص بيشتغل لما تدوس «تحقق».',
          actionLabel: 'تحقق',
          onAction: check,
        );
      case UpdatePhase.checking:
        return const UpdateRow(
          status: 'بنتحقق من آخر نسخة…',
          actionLabel: 'بنتحقق…',
          busy: true,
        );
      case UpdatePhase.upToDate:
        return UpdateRow(
          status: version == null
              ? 'إنت على آخر نسخة'
              : 'إنت على آخر نسخة ($version)',
          detail: 'مفيش حاجة تتنزّل دلوقتي.',
          actionLabel: 'تحقق',
          onAction: check,
        );
      case UpdatePhase.available:
        return UpdateRow(
          status: version == null
              ? 'فيه نسخة أحدث — نزّلها'
              : 'فيه نسخة أحدث ($version) — نزّلها',
          detail: [
            if (size != null) 'الحجم $size',
            ?info?.releaseNotes,
          ].join(' · '),
          actionLabel: _canInstallHere ? 'نزّل التحديث' : 'افتح لينك التحميل',
          onAction: downloadUpdate,
        );
      case UpdatePhase.checkFailed:
        final message = download?.message;
        return UpdateRow(
          status: message ?? 'مش قادر أتحقق دلوقتي',
          detail: 'لو النت قطع، جرّب تاني بعد شوية.',
          actionLabel: 'جرّب تاني',
          onAction: download == null ? check : downloadUpdate,
        );
      case UpdatePhase.downloading:
        final progress = download?.progress;
        final percent = progress == null ? null : (progress * 100).round();
        return UpdateRow(
          status: percent == null
              ? 'بننزّل التحديث…'
              : 'بننزّل التحديث… ${n(percent)}٪',
          detail: size == null ? null : 'الحجم $size',
          progress: progress,
          busy: true,
          secondaryLabel: 'إلغاء',
          onSecondary: cancelDownload,
        );
      case UpdatePhase.ready:
        return UpdateRow(
          status: 'التنزيل خلص. دوس «ثبّت» وسيبه يثبت فوق القديم.',
          detail: size == null ? null : 'الحجم $size',
          actionLabel: 'ثبّت',
          onAction: installUpdate,
        );
      case UpdatePhase.permissionNeeded:
        return UpdateRow(
          status: 'أندرويد مش سامح للتطبيق ده يثبّت تطبيقات.',
          detail: 'اسمح له من الشاشة اللي هتفتح، وبعدين ارجع دوس «ثبّت».',
          actionLabel: 'اسمح',
          onAction: allowInstall,
        );
      case UpdatePhase.installFailed:
        return UpdateRow(
          status: 'مش قادر أفتح شاشة التثبيت.',
          detail: 'افتح ملف التنزيل من مدير الملفات، أو جرّب تاني.',
          actionLabel: 'جرّب تاني',
          onAction: installUpdate,
        );
    }
  }

  static String? _sizeLabel(int? bytes, String Function(int) n) {
    if (bytes == null || bytes <= 0) return null;
    final megabytes = bytes / (1024 * 1024);
    if (megabytes < 1) {
      return '${n((bytes / 1024).round())} كيلو';
    }
    final rounded = megabytes.round();
    return '${n(rounded)} ميجا';
  }
}
