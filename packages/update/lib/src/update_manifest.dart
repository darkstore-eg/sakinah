import 'dart:convert';

/// The static release manifest the app reads to learn about a newer build.
///
/// One small JSON document, served over HTTPS from the repository:
///
/// ```json
/// {
///   "schema": 1,
///   "latest_version": "1.1.0",
///   "latest_version_code": 2,
///   "minimum_supported_version": "1.0.0",
///   "download_url": "https://github.com/darkstore-eg/sakinah/releases/download/apk-run-6/app-release.apk",
///   "changelog": "ما الجديد في هذه النسخة",
///   "release_date": "2026-12-31"
/// }
/// ```
///
/// [tryParse] is strict about everything that decides an update and
/// One APK a manifest points at.
final class UpdateAsset {
  const UpdateAsset({required this.url, this.sizeBytes});

  final Uri url;

  /// The published size in bytes, when the manifest carries one.
  final int? sizeBytes;
}

/// ignores keys it does not know: a manifest this build cannot fully
/// understand is no manifest at all, because "no update known" is the only
/// safe answer to data that may be newer than the reader.
final class UpdateManifest {
  const UpdateManifest({
    required this.latestVersion,
    required this.minimumSupportedVersion,
    this.latestVersionCode,
    this.downloadUrl,
    this.downloadSizeBytes,
    this.downloadByAbi = const <String, UpdateAsset>{},
    this.changelog,
    this.releaseDate,
  });

  /// The newest manifest schema this build understands. A manifest that
  /// declares a higher one is ignored instead of half-read.
  static const int supportedSchema = 1;

  /// Version name of the newest published build, e.g. `1.1.0`.
  final String latestVersion;

  /// Oldest version name still supported; below it the update is required.
  final String minimumSupportedVersion;

  /// Android version code of the newest build, when the manifest carries
  /// one. Android replaces an install only with a strictly higher code, so
  /// this decides whether an APK can replace the running one at all.
  final int? latestVersionCode;

  /// HTTPS URL of the APK to download. Anything else is rejected.
  final Uri? downloadUrl;

  /// The same build split by ABI, when the manifest names them: `arm64-v8a`
  /// and `armeabi-v7a` are the keys the app asks for. Empty on a manifest
  /// that predates them, and then [downloadUrl] is the only file.
  final Map<String, UpdateAsset> downloadByAbi;

  /// The file to fetch on a phone whose primary ABI is [abi]: the file for
  /// that ABI when the manifest names one, and the universal file otherwise.
  /// A 32-bit phone that is handed the arm64 build cannot install it at all,
  /// so this never guesses.
  UpdateAsset? assetFor(String? abi) {
    if (abi != null) {
      final exact = downloadByAbi[abi];
      if (exact != null) return exact;
    }
    final fallback = downloadUrl;
    if (fallback == null) return null;
    return UpdateAsset(url: fallback, sizeBytes: downloadSizeBytes);
  }

  /// Size of the published APK in bytes, when the manifest carries one.
  /// The in-app download compares the file it got against this: a file that
  /// ends short is deleted instead of being offered to the installer.
  final int? downloadSizeBytes;

  /// Short "what is new" text, shown as written.
  final String? changelog;

  /// Publication date of the newest build.
  final DateTime? releaseDate;

  /// Parses [source] — a JSON string, or an already-decoded object — and
  /// returns null when it is not a manifest this build can act on.
  static UpdateManifest? tryParse(Object? source) {
    final Object? decoded;
    if (source is String) {
      try {
        decoded = jsonDecode(source);
      } on FormatException {
        return null;
      }
    } else {
      decoded = source;
    }
    if (decoded is! Map<Object?, Object?>) return null;

    final schema = decoded['schema'];
    if (schema != null && (schema is! int || schema > supportedSchema)) {
      return null;
    }

    final latest = _text(decoded['latest_version'] ?? decoded['latest']);
    final minimum = _text(
      decoded['minimum_supported_version'] ?? decoded['minimum'],
    );
    if (latest == null || minimum == null) return null;

    final rawCode = decoded['latest_version_code'] ?? decoded['version_code'];
    final int? code;
    if (rawCode == null) {
      code = null;
    } else if (rawCode is int && rawCode >= 0) {
      code = rawCode;
    } else {
      return null;
    }

    final rawUrl = _text(decoded['download_url']);
    Uri? url;
    if (rawUrl != null) {
      url = Uri.tryParse(rawUrl);
      // HTTPS only, no exceptions: targetSdk 36 blocks cleartext, and this
      // link is the one thing the app hands a person to act on.
      if (url == null || !url.isAbsolute || !url.isScheme('https')) {
        return null;
      }
      if (url.host.isEmpty) return null;
    }

    final rawSize = decoded['download_size_bytes'];
    final int? size;
    if (rawSize == null) {
      size = null;
    } else if (rawSize is int && rawSize > 0) {
      size = rawSize;
    } else {
      // A size that is not a positive integer is not a size this build can
      // check against, and refusing the whole manifest over it would take
      // the update away for a cosmetic field.
      size = null;
    }

    // The per-ABI files are optional: a manifest that names none is read
    // exactly as before, and one entry that fails the HTTPS rule is dropped
    // rather than taking the whole update away.
    final byAbi = <String, UpdateAsset>{};
    final rawByAbi = decoded['download_by_abi'];
    if (rawByAbi is Map<Object?, Object?>) {
      for (final entry in rawByAbi.entries) {
        final key = _text(entry.key);
        final value = entry.value;
        if (key == null || value is! Map<Object?, Object?>) continue;
        final asset = _asset(value);
        if (asset != null) byAbi[key] = asset;
      }
    }

    return UpdateManifest(
      latestVersion: latest,
      minimumSupportedVersion: minimum,
      latestVersionCode: code,
      downloadUrl: url,
      downloadSizeBytes: size,
      downloadByAbi: byAbi,
      changelog: _text(decoded['changelog']),
      releaseDate: _date(_text(decoded['release_date'])),
    );
  }

  /// One APK the manifest points at: the HTTPS link and the size the app
  /// checks the downloaded file against.
  static UpdateAsset? _asset(Map<Object?, Object?> raw) {
    final text = _text(raw['url']);
    if (text == null) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || !uri.isAbsolute || !uri.isScheme('https')) return null;
    if (uri.host.isEmpty) return null;
    final rawSize = raw['size_bytes'];
    return UpdateAsset(
      url: uri,
      sizeBytes: rawSize is int && rawSize > 0 ? rawSize : null,
    );
  }

  static String? _text(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static DateTime? _date(String? value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return null;
    // "2026-12-31" is a calendar date, not an instant: pin it to UTC so the
    // same manifest reads the same in every timezone, and so a test that
    // runs under Africa/Cairo and under UTC sees one answer.
    if (!value.contains('T')) {
      return DateTime.utc(parsed.year, parsed.month, parsed.day);
    }
    return parsed;
  }
}
