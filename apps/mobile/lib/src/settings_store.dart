import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

/// [SettingsStore] backed by shared_preferences: one JSON string under
/// one key, so a new setting does not need a new migration.
final class SharedPreferencesSettingsStore implements SettingsStore {
  SharedPreferencesSettingsStore({this.key = 'sakina.settings.v1'});

  final String key;

  @override
  Future<AppSettings?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return AppSettings.fromJson(decoded.cast<String, Object?>());
    } on FormatException {
      // A corrupted entry must not stop the app from starting.
      return null;
    }
  }

  @override
  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(settings.toJson()));
  }
}
