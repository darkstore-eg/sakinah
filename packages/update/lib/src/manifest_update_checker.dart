import 'package:sakina_core/core.dart';

import 'update_checker.dart';
import 'update_info.dart';
import 'update_manifest.dart';
import 'update_policy.dart';

/// Reads the manifest body, or returns null when it could not be read.
///
/// The app supplies this, so the package stays free of `dart:io` and of any
/// HTTP client and can be tested against every failure without a socket.
typedef ManifestFetcher = Future<String?> Function(Uri url);

/// An [UpdateChecker] over the static release manifest.
///
/// Every failure ends in [UpdateAvailability.unknown] inside a [Success]:
/// offline, DNS, TLS, a timeout, a non-200 answer, an empty body, malformed
/// JSON, a schema this build does not know, a download link that is not
/// HTTPS. A prayer app has to open and work with no network at all, so this
/// check is never allowed to fail loudly or to hold anything up.
final class ManifestUpdateChecker implements UpdateChecker {
  const ManifestUpdateChecker({
    required this.manifestUrl,
    required this.fetch,
    this.policy = const UpdatePolicy(),
    this.timeout = const Duration(seconds: 4),
  });

  final Uri manifestUrl;
  final ManifestFetcher fetch;
  final UpdatePolicy policy;

  /// How long the whole read may take before it counts as "no answer".
  final Duration timeout;

  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async {
    final manifest = await _read();
    if (manifest == null) return const Success(UpdateInfo.unknown());

    final url = manifest.downloadUrl;
    if (url == null) return const Success(UpdateInfo.unknown());

    final decision = policy.decide(
      currentVersion: currentVersion,
      latestVersion: manifest.latestVersion,
      minimumSupportedVersion: manifest.minimumSupportedVersion,
    );
    if (decision == UpdateAvailability.unknown) {
      return const Success(UpdateInfo.unknown());
    }

    final code = manifest.latestVersionCode;
    final codeIsNewer = code != null && code > currentVersionCode;
    final UpdateAvailability availability;
    if (code != null && !codeIsNewer) {
      // The published build is the one this device already has, or older.
      availability = UpdateAvailability.upToDate;
    } else if (decision == UpdateAvailability.updateRequired) {
      availability = UpdateAvailability.updateRequired;
    } else if (decision == UpdateAvailability.updateAvailable || codeIsNewer) {
      availability = UpdateAvailability.updateAvailable;
    } else {
      availability = UpdateAvailability.upToDate;
    }

    return Success(
      UpdateInfo(
        availability: availability,
        latestVersion: manifest.latestVersion,
        latestVersionCode: code,
        minimumSupportedVersion: manifest.minimumSupportedVersion,
        releaseDate: manifest.releaseDate,
        releaseNotes: manifest.changelog,
        downloadSizeBytes: manifest.downloadSizeBytes,
        assetsByAbi: manifest.downloadByAbi,
        platformUrls: availability == UpdateAvailability.upToDate
            ? const <UpdatePlatform, Uri>{}
            : {UpdatePlatform.android: url, UpdatePlatform.web: url},
      ),
    );
  }

  Future<UpdateManifest?> _read() async {
    if (!manifestUrl.isScheme('https') || manifestUrl.host.isEmpty) return null;
    try {
      final body = await fetch(manifestUrl).timeout(timeout);
      if (body == null || body.isEmpty) return null;
      return UpdateManifest.tryParse(body);
    } catch (_) {
      // Offline, timeout, TLS, a fetcher that throws: one answer, and it is
      // never an error the app has to handle.
      return null;
    }
  }
}
