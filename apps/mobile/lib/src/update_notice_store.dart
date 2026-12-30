import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the version code a person has already been told about, so the
/// same update is not offered again on every launch.
abstract interface class UpdateNoticeStore {
  /// The version code last dismissed or acted on, or null if none.
  Future<int?> dismissedVersionCode();

  Future<void> dismiss(int versionCode);
}

/// [UpdateNoticeStore] over shared_preferences: one integer under one key.
final class SharedPreferencesUpdateNoticeStore implements UpdateNoticeStore {
  SharedPreferencesUpdateNoticeStore({
    this.key = 'sakina.update.dismissed_version_code.v1',
  });

  final String key;

  @override
  Future<int?> dismissedVersionCode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(key);
    } catch (_) {
      // A broken preferences store must not surface here: the worst case
      // is the notice showing again on the next launch.
      return null;
    }
  }

  @override
  Future<void> dismiss(int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(key, versionCode);
    } catch (_) {
      // Same: failing to remember a dismissal is not worth an error.
      return;
    }
  }
}

/// In-memory [UpdateNoticeStore] for tests and for platforms without
/// shared_preferences wired in.
final class MemoryUpdateNoticeStore implements UpdateNoticeStore {
  MemoryUpdateNoticeStore([this._code]);

  int? _code;

  @override
  Future<int?> dismissedVersionCode() async => _code;

  @override
  Future<void> dismiss(int versionCode) async => _code = versionCode;
}
