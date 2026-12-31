import 'package:shared_preferences/shared_preferences.dart';

/// What the app keeps between launches for the remote config.
///
/// Two different things live here on purpose: the last good file (so the
/// app opens with it offline) and the person's own record of what they have
/// already seen (so a dismissed announcement stays dismissed).
abstract interface class RemoteConfigStore {
  /// The last config body that parsed, or null when there is none.
  Future<String?> readBody();

  /// When that body was fetched. Null when there is no body.
  Future<DateTime?> readFetchedAt();

  /// Replaces the cached body. Called only after the body parsed: a broken
  /// download must never overwrite the last good one.
  Future<void> write({required String body, required DateTime fetchedAt});

  /// Announcement ids this device has already shown and dismissed.
  Future<Set<String>> seenAnnouncementIds();

  Future<void> markAnnouncementSeen(String id);

  /// Announcement ids that already raised their local notification, so
  /// `notify: true` rings once and not on every launch.
  Future<Set<String>> notifiedAnnouncementIds();

  Future<void> markAnnouncementNotified(String id);
}

/// [RemoteConfigStore] over shared_preferences.
///
/// Every method swallows storage failures: a broken preferences store must
/// cost a cache hit, never an error on screen.
final class SharedPreferencesRemoteConfigStore implements RemoteConfigStore {
  SharedPreferencesRemoteConfigStore({
    this.bodyKey = 'sakina.remote_config.body.v1',
    this.fetchedAtKey = 'sakina.remote_config.fetched_at_ms.v1',
    this.seenKey = 'sakina.remote_config.seen_announcements.v1',
    this.notifiedKey = 'sakina.remote_config.notified_announcements.v1',
  });

  final String bodyKey;
  final String fetchedAtKey;
  final String seenKey;
  final String notifiedKey;

  @override
  Future<String?> readBody() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final body = prefs.getString(bodyKey);
      if (body == null || body.trim().isEmpty) return null;
      return body;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<DateTime?> readFetchedAt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final millis = prefs.getInt(fetchedAtKey);
      if (millis == null) return null;
      return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write({
    required String body,
    required DateTime fetchedAt,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(bodyKey, body);
      await prefs.setInt(
        fetchedAtKey,
        fetchedAt.toUtc().millisecondsSinceEpoch,
      );
    } catch (_) {
      // The app still runs on what it has in memory; the next launch
      // fetches again.
      return;
    }
  }

  @override
  Future<Set<String>> seenAnnouncementIds() => _readSet(seenKey);

  @override
  Future<void> markAnnouncementSeen(String id) => _add(seenKey, id);

  @override
  Future<Set<String>> notifiedAnnouncementIds() => _readSet(notifiedKey);

  @override
  Future<void> markAnnouncementNotified(String id) => _add(notifiedKey, id);

  Future<Set<String>> _readSet(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getStringList(key) ?? const <String>[]).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> _add(String key, String id) async {
    if (id.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = (prefs.getStringList(key) ?? const <String>[]).toSet()
        ..add(id);
      await prefs.setStringList(key, current.toList());
    } catch (_) {
      return;
    }
  }
}

/// In-memory [RemoteConfigStore] for tests and for a build with no storage.
final class MemoryRemoteConfigStore implements RemoteConfigStore {
  MemoryRemoteConfigStore({
    String? body,
    DateTime? fetchedAt,
    Set<String>? seen,
    Set<String>? notified,
  }) {
    _body = body;
    _fetchedAt = fetchedAt;
    _seen = {...?seen};
    _notified = {...?notified};
  }

  String? _body;
  DateTime? _fetchedAt;
  late Set<String> _seen;
  late Set<String> _notified;

  /// Number of writes, so a test can prove a broken body never replaced a
  /// good cache entry.
  int writes = 0;

  @override
  Future<String?> readBody() async => _body;

  @override
  Future<DateTime?> readFetchedAt() async => _fetchedAt;

  @override
  Future<void> write({
    required String body,
    required DateTime fetchedAt,
  }) async {
    _body = body;
    _fetchedAt = fetchedAt;
    writes++;
  }

  @override
  Future<Set<String>> seenAnnouncementIds() async => {..._seen};

  @override
  Future<void> markAnnouncementSeen(String id) async => _seen.add(id);

  @override
  Future<Set<String>> notifiedAnnouncementIds() async => {..._notified};

  @override
  Future<void> markAnnouncementNotified(String id) async => _notified.add(id);
}
