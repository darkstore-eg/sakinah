/// Loads the adhkar corpus from the asset bundle.
///
/// The load is lazy and memoised: opening the adhkar tab is the only thing
/// that reads the file, and it is read once per process. App start never
/// touches it, so the section cannot slow startup.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'model.dart';

/// Where the corpus comes from.
abstract interface class AdhkarRepository {
  Future<AdhkarCorpus> load();
}

/// Reads the bundled JSON. [assetKeys] is tried in order so the same class
/// works from inside the package's own tests (plain key) and from the app
/// (package-prefixed key).
final class AssetAdhkarRepository implements AdhkarRepository {
  AssetAdhkarRepository({
    AssetBundle? bundle,
    List<String>? assetKeys,
  })  : _bundle = bundle,
        assetKeys = assetKeys ??
            const [
              'packages/sakina_adhkar/assets/adhkar_hisn_almuslim.json',
              'assets/adhkar_hisn_almuslim.json',
            ];

  final AssetBundle? _bundle;
  final List<String> assetKeys;
  Future<AdhkarCorpus>? _cached;

  @override
  Future<AdhkarCorpus> load() => _cached ??= _load();

  Future<AdhkarCorpus> _load() async {
    final bundle = _bundle ?? rootBundle;
    Object? lastError;
    for (final key in assetKeys) {
      try {
        final raw = await bundle.loadString(key);
        final decoded = jsonDecode(raw);
        if (decoded is! Map) {
          throw FormatException('$key is not a JSON object');
        }
        return AdhkarCorpus.fromJson(decoded.cast<String, Object?>());
      } on Object catch (error) {
        lastError = error;
      }
    }
    throw AdhkarLoadFailure(assetKeys: assetKeys, cause: lastError);
  }
}

/// The corpus could not be read. The screen shows this instead of an empty
/// list, so a broken asset is never mistaken for "no adhkar".
final class AdhkarLoadFailure implements Exception {
  const AdhkarLoadFailure({required this.assetKeys, this.cause});

  final List<String> assetKeys;
  final Object? cause;

  @override
  String toString() =>
      'AdhkarLoadFailure(tried ${assetKeys.join(', ')}, cause: $cause)';
}
