import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What an in-app update download is doing.
enum UpdateDownloadStatus { running, done, failed }

/// One progress report from the platform downloader.
final class UpdateDownload {
  const UpdateDownload({
    required this.status,
    this.received = 0,
    this.total,
    this.message,
  });

  final UpdateDownloadStatus status;
  final int received;
  final int? total;

  /// Why it failed, in the words the row shows. Null unless [status] is
  /// [UpdateDownloadStatus.failed].
  final String? message;

  /// 0..1 while the total is known. Null when the server sent no length:
  /// the row then shows a spinner instead of a percentage it invented.
  double? get progress {
    final total = this.total;
    if (total == null || total <= 0) return null;
    return (received / total).clamp(0.0, 1.0);
  }

  static UpdateDownload fromMap(Object? raw) {
    if (raw is! Map) {
      return const UpdateDownload(status: UpdateDownloadStatus.failed);
    }
    final status = switch (raw['status']) {
      'done' => UpdateDownloadStatus.done,
      'failed' => UpdateDownloadStatus.failed,
      _ => UpdateDownloadStatus.running,
    };
    final received = raw['received'];
    final total = raw['total'];
    final message = raw['message'];
    return UpdateDownload(
      status: status,
      received: received is int ? received : 0,
      total: total is int && total > 0 ? total : null,
      message: message is String && message.isNotEmpty ? message : null,
    );
  }
}

/// Downloading the APK and handing it to the system installer.
///
/// Kept behind an interface so the whole flow — check, download, install —
/// is testable without Android, and so a platform that cannot do it (iOS,
/// web) is a property of the implementation rather than a branch in the UI.
abstract interface class UpdateInstaller {
  /// Whether this platform downloads and installs an APK itself. False on
  /// iOS and web, where the row opens the download link instead.
  bool get supported;

  /// Whether Android will let this app start an install at all
  /// (`REQUEST_INSTALL_PACKAGES` / "install unknown apps").
  Future<bool> canInstallPackages();

  /// Opens the system screen where that is allowed. Returns whether it is
  /// allowed afterwards.
  Future<bool> openInstallPermissionSettings();

  /// Progress of the download, as it happens.
  Stream<UpdateDownload> get downloads;

  /// The phone's primary ABI, e.g. `arm64-v8a` or `armeabi-v7a`. Null on a
  /// platform that does not report one. The manifest carries a file per ABI,
  /// so this decides which one the download fetches: a 32-bit phone cannot
  /// install the arm64 build at all, and a 64-bit phone need not fetch the
  /// universal one.
  Future<String?> abi();

  /// Starts downloading [url] into the app's own files. [expectedBytes] is
  /// the size the manifest published; a download that ends at another size
  /// is deleted and reported as failed.
  Future<void> download(Uri url, {required int expectedBytes});

  /// Hands the downloaded file to the system installer. Returns false when
  /// nothing could be started.
  Future<bool> install();

  /// Stops a download that is running and deletes the partial file.
  Future<void> cancel();
}

/// [UpdateInstaller] over the app's own platform channel.
///
/// The download runs in Kotlin, not in Dart: a 100 MB file over a phone
/// connection must survive the Flutter isolate being busy, and the APK has
/// to land in the app's files directory so the FileProvider can hand it to
/// the installer.
final class PlatformUpdateInstaller implements UpdateInstaller {
  PlatformUpdateInstaller({MethodChannel? channel, EventChannel? events})
    : _channel =
          channel ??
          const MethodChannel('com.sakina.sakina_mobile/update_installer'),
      _events =
          events ??
          const EventChannel('com.sakina.sakina_mobile/update_download');

  final MethodChannel _channel;
  final EventChannel _events;
  Stream<UpdateDownload>? _downloads;

  @override
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Stream<UpdateDownload> get downloads => _downloads ??= _events
      .receiveBroadcastStream()
      .map(UpdateDownload.fromMap)
      .handleError((Object _) {});

  @override
  Future<String?> abi() async {
    if (!supported) return null;
    try {
      final abi = await _channel.invokeMethod<String>('abi');
      return abi == null || abi.isEmpty ? null : abi;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> canInstallPackages() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('canInstall') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> openInstallPermissionSettings() async {
    if (!supported) return false;
    try {
      await _channel.invokeMethod<bool>('openInstallPermission');
      // Some builds return nothing from that screen; re-read the state
      // instead of guessing what the user chose.
      return await canInstallPackages();
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> download(Uri url, {required int expectedBytes}) async {
    if (!supported) throw StateError('this platform downloads nothing');
    await _channel.invokeMethod<void>('download', {
      'url': url.toString(),
      'expectedBytes': expectedBytes,
    });
  }

  @override
  Future<bool> install() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('install') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> cancel() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>('cancel');
    } on PlatformException {
      // Nothing was running.
    } on MissingPluginException {
      // Not Android.
    }
  }
}

/// The installer of a build that has none: every call is a no-op and
/// [supported] is false, so the row offers the download link instead of a
/// download that cannot happen.
final class UnsupportedUpdateInstaller implements UpdateInstaller {
  const UnsupportedUpdateInstaller();

  @override
  bool get supported => false;

  @override
  Future<String?> abi() async => null;

  @override
  Future<bool> canInstallPackages() async => false;

  @override
  Future<bool> openInstallPermissionSettings() async => false;

  @override
  Stream<UpdateDownload> get downloads => const Stream<UpdateDownload>.empty();

  @override
  Future<void> download(Uri url, {required int expectedBytes}) async {}

  @override
  Future<bool> install() async => false;

  @override
  Future<void> cancel() async {}
}
