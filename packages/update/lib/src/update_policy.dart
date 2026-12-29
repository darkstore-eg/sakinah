import 'dart:convert';

import 'semantic_version.dart';
import 'update_info.dart';

/// Pure update decision logic: no network, no platform, no I/O.
///
/// Any input that cannot be understood — a malformed version, a malformed
/// manifest, or a minimum above the latest — yields
/// [UpdateAvailability.unknown] rather than forcing or offering an update
/// on bad data.
final class UpdatePolicy {
  const UpdatePolicy();

  /// Decides from already-extracted version strings.
  UpdateAvailability decide({
    required String currentVersion,
    required String? latestVersion,
    required String? minimumSupportedVersion,
  }) {
    final current = SemanticVersion.tryParse(currentVersion);
    final latest = SemanticVersion.tryParse(latestVersion);
    final minimum = SemanticVersion.tryParse(minimumSupportedVersion);
    if (current == null || latest == null || minimum == null) {
      return UpdateAvailability.unknown;
    }
    if (minimum.compareTo(latest) > 0) return UpdateAvailability.unknown;
    if (current.compareTo(minimum) < 0) {
      return UpdateAvailability.updateRequired;
    }
    if (current.compareTo(latest) < 0) {
      return UpdateAvailability.updateAvailable;
    }
    return UpdateAvailability.upToDate;
  }

  /// Decides from a static JSON manifest carrying `latest` and `minimum`
  /// (the `latest_version` / `minimum_supported_version` spellings are
  /// accepted too).
  UpdateAvailability decideFromManifest({
    required String currentVersion,
    required String manifestJson,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(manifestJson);
    } on FormatException {
      return UpdateAvailability.unknown;
    }
    if (decoded is! Map) return UpdateAvailability.unknown;
    final latest = decoded['latest'] ?? decoded['latest_version'];
    final minimum = decoded['minimum'] ?? decoded['minimum_supported_version'];
    return decide(
      currentVersion: currentVersion,
      latestVersion: latest is String ? latest : null,
      minimumSupportedVersion: minimum is String ? minimum : null,
    );
  }
}
