/// The smallest storage the section needs.
///
/// The surface is this small on purpose: it lets the tests run without a
/// platform plugin, and it keeps the section from reaching for anything
/// bigger than a key-value box on the device.
library;

import 'package:shared_preferences/shared_preferences.dart';

import 'preferences.dart';

abstract interface class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

/// In-memory store for tests and for a build with no persistence.
final class InMemoryKeyValueStore implements KeyValueStore {
  InMemoryKeyValueStore([Map<String, String>? seed])
      : _values = <String, String>{...?seed};

  final Map<String, String> _values;

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> remove(String key) async => _values.remove(key);
}

/// Store backed by shared_preferences: the phone's own app storage on
/// Android and iOS, the browser's local storage on the web. Nothing here
/// talks to a server.
final class SharedPreferencesKeyValueStore implements KeyValueStore {
  @override
  Future<String?> read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> write(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  @override
  Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}

/// Where the section's record lives, and the one key it is kept under.
final class FastingPreferencesStore {
  const FastingPreferencesStore({required this.store});

  final KeyValueStore store;

  static const String key = 'sakina.fasting.preferences.v1';

  Future<FastingPreferences> load() async =>
      FastingPreferences.decode(await store.read(key));

  Future<void> save(FastingPreferences preferences) =>
      store.write(key, preferences.encode());
}
