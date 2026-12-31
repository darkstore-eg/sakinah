import 'update_manifest.dart';

/// Platform an update check is performed for.
enum UpdatePlatform { android, ios, web }

/// What an update check concluded for the running build.
enum UpdateAvailability {
  /// The running build is the latest known version.
  upToDate,

  /// A newer version exists; updating is optional.
  updateAvailable,

  /// The running build is below the minimum supported version.
  updateRequired,

  /// No conclusion could be reached (offline, manifest missing, ...).
  unknown,
}

/// Version facts an update decision is based on.
///
/// Mirrors the planned static manifest fields (`latest_version`,
/// `version_code`, `minimum_supported_version`, `release_date`,
/// `release_notes`, `platform_urls`) without prescribing transport.
final class UpdateInfo {
  const UpdateInfo({
    required this.availability,
    this.latestVersion,
    this.latestVersionCode,
    this.minimumSupportedVersion,
    this.releaseDate,
    this.releaseNotes,
    this.downloadSizeBytes,
    this.assetsByAbi = const {},
    this.platformUrls = const {},
  });

  const UpdateInfo.unknown() : this(availability: UpdateAvailability.unknown);

  final UpdateAvailability availability;
  final String? latestVersion;
  final int? latestVersionCode;
  final String? minimumSupportedVersion;
  final DateTime? releaseDate;
  final String? releaseNotes;

  /// Size of the published build in bytes, when the manifest says.
  final int? downloadSizeBytes;

  /// The same build per ABI, when the manifest names them. Empty means the
  /// universal file at [platformUrls] is the only one to fetch.
  final Map<String, UpdateAsset> assetsByAbi;

  /// The file to fetch on a phone whose primary ABI is [abi]: the one built
  /// for it when the manifest names one, the universal file otherwise.
  UpdateAsset? assetFor(String? abi) {
    if (abi != null) {
      final exact = assetsByAbi[abi];
      if (exact != null) return exact;
    }
    final url = platformUrls[UpdatePlatform.android];
    if (url == null) return null;
    return UpdateAsset(url: url, sizeBytes: downloadSizeBytes);
  }

  /// Official store/page URL per platform, when the manifest provides one.
  final Map<UpdatePlatform, Uri> platformUrls;

  bool get mustUpdate => availability == UpdateAvailability.updateRequired;
  bool get canUpdate =>
      availability == UpdateAvailability.updateAvailable || mustUpdate;
}
