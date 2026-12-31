import 'dart:async';

import 'remote_config.dart';
import 'remote_config_store.dart';

/// Reads the config file. Null means "no answer" and is never an error.
typedef RemoteConfigFetcher = Future<String?> Function(Uri url);

/// Where the config in hand came from.
enum RemoteConfigSource {
  /// Nothing readable anywhere: the app runs on [RemoteConfig.empty].
  none,

  /// The last good file, kept on the device.
  cache,

  /// The file that was just fetched.
  network,
}

/// Loads the remote config and keeps the last good copy.
///
/// The rules, in order:
///
/// 1. The cached body is applied first, so the app opens with the right
///    flags and announcements before any network call.
/// 2. A fetch happens only when there is no cache or the cache is older
///    than [refreshInterval] (6 hours). Opening the app ten times in a
///    minute makes one request, not ten.
/// 3. A failed fetch changes nothing. A body that does not parse does not
///    overwrite the last good one: a broken deploy on the CDN costs a
///    stale config, never an empty one.
/// 4. Nothing here throws. The worst case is the previous config.
final class RemoteConfigController {
  RemoteConfigController({
    required this.store,
    required this.fetch,
    required this.url,
    DateTime Function()? clock,
    this.refreshInterval = const Duration(hours: 6),
    this.timeout = const Duration(seconds: 5),
  }) : _clock = clock ?? DateTime.now;

  final RemoteConfigStore store;
  final RemoteConfigFetcher fetch;
  final Uri url;

  /// How long a fetched body stays fresh. No request is made inside this
  /// window, however many times the app opens.
  final Duration refreshInterval;

  /// How long one fetch may take before it counts as no answer.
  final Duration timeout;

  final DateTime Function() _clock;

  /// Called after the config in hand changes, so a widget can rebuild.
  void Function()? onChanged;

  RemoteConfig _config = RemoteConfig.empty;
  RemoteConfigSource _source = RemoteConfigSource.none;
  bool _loaded = false;

  /// The config to act on. Never null: an empty config is the no-cache
  /// answer and every feature is on in it.
  RemoteConfig get config => _config;

  RemoteConfigSource get source => _source;

  /// True once a cache or a network read has been applied. False means the
  /// app is on [RemoteConfig.empty].
  bool get loaded => _loaded;

  /// Applies the cache, then refreshes when it is stale.
  ///
  /// Safe to call on every launch: the network part is skipped while the
  /// cache is fresh.
  Future<void> load() async {
    await _applyCache();
    await refreshIfStale();
  }

  /// Fetches only when the cache is missing or older than
  /// [refreshInterval].
  Future<void> refreshIfStale() async {
    if (!await _isStale()) return;
    await refresh();
  }

  /// Fetches once and applies the answer, if it is readable.
  Future<void> refresh() async {
    final String? body;
    try {
      body = await fetch(url).timeout(timeout);
    } catch (_) {
      // Offline, a timeout, a fetcher that throws: keep what we have.
      return;
    }
    if (body == null || body.trim().isEmpty) return;
    final parsed = RemoteConfig.tryParse(body);
    if (parsed == null) return;

    _config = parsed;
    _source = RemoteConfigSource.network;
    _loaded = true;
    onChanged?.call();
    // Written after the config is live: a slow disk must not delay the
    // flags, and a failed write only costs a fetch next launch.
    await store.write(body: body, fetchedAt: _clock().toUtc());
  }

  Future<void> _applyCache() async {
    final body = await store.readBody();
    if (body == null) return;
    final parsed = RemoteConfig.tryParse(body);
    if (parsed == null) return;
    _config = parsed;
    _source = RemoteConfigSource.cache;
    _loaded = true;
    onChanged?.call();
  }

  Future<bool> _isStale() async {
    final fetchedAt = await store.readFetchedAt();
    if (fetchedAt == null) return true;
    final age = _clock().toUtc().difference(fetchedAt.toUtc());
    // A negative age means the clock moved backwards since the write; fetch
    // rather than trust a timestamp from the future.
    if (age.isNegative) return true;
    return age >= refreshInterval;
  }
}
