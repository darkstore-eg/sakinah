/// The daily counter's storage.
///
/// One record holds today's taps for the whole book. When the local date
/// changes the record is dropped and counting starts again, which is what
/// "the day's progress" means for adhkar. Everything is local: no network,
/// no account, no analytics.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'model.dart';

/// The minimum storage the counter needs. Keeping it this small is what
/// lets the tests run without a platform plugin.
abstract interface class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

/// In-memory store for tests and for a build with no persistence.
final class InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> remove(String key) async => _values.remove(key);
}

/// Store backed by shared_preferences (Android, iOS and web).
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

/// Today's taps, keyed by dhikr id.
final class AdhkarProgress {
  const AdhkarProgress({required this.day, this.taps = const <String, int>{}});

  /// Local calendar day this record belongs to (`yyyy-mm-dd`).
  final String day;
  final Map<String, int> taps;

  int tapsFor(String dhikrId) => taps[dhikrId] ?? 0;

  bool isComplete(Dhikr dhikr) => tapsFor(dhikr.id) >= dhikr.count;

  int completedIn(AdhkarCategory category) =>
      category.items.where(isComplete).length;

  bool isCategoryComplete(AdhkarCategory category) =>
      completedIn(category) == category.items.length;

  AdhkarProgress withTap(Dhikr dhikr) {
    final current = tapsFor(dhikr.id);
    if (current >= dhikr.count) return this;
    return AdhkarProgress(
      day: day,
      taps: {...taps, dhikr.id: current + 1},
    );
  }

  AdhkarProgress without(Iterable<String> ids) {
    final next = {...taps};
    for (final id in ids) {
      next.remove(id);
    }
    return AdhkarProgress(day: day, taps: next);
  }

  Map<String, Object?> toJson() => {'day': day, 'taps': taps};

  factory AdhkarProgress.fromJson(Map<String, Object?> json) {
    final day = json['day'];
    final taps = json['taps'];
    if (day is! String || day.isEmpty) {
      throw const FormatException('progress without a day');
    }
    return AdhkarProgress(
      day: day,
      taps: {
        if (taps is Map)
          for (final entry in taps.entries)
            if (entry.key is String && entry.value is int)
              entry.key as String: entry.value as int,
      },
    );
  }
}

/// Reads and writes today's record, rolling over at midnight local time.
final class AdhkarProgressStore {
  AdhkarProgressStore({
    required this.store,
    required this.clock,
    this.key = 'sakina.adhkar.progress.v1',
  });

  final KeyValueStore store;
  final DateTime Function() clock;
  final String key;

  String get todayKey {
    final now = clock();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }

  Future<AdhkarProgress> load() async {
    final today = todayKey;
    final raw = await store.read(key);
    if (raw == null || raw.isEmpty) return AdhkarProgress(day: today);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return AdhkarProgress(day: today);
      final stored = AdhkarProgress.fromJson(decoded.cast<String, Object?>());
      // A record from an earlier day is yesterday's progress: start over.
      if (stored.day != today) return AdhkarProgress(day: today);
      return stored;
    } on FormatException {
      // A corrupted record must not stop the section from opening.
      return AdhkarProgress(day: today);
    }
  }

  Future<AdhkarProgress> tap(Dhikr dhikr) async {
    final current = await load();
    final next = current.withTap(dhikr);
    if (next == current) return current;
    await _save(next);
    return next;
  }

  Future<AdhkarProgress> resetCategory(AdhkarCategory category) async {
    final current = await load();
    final next = current.without(category.items.map((item) => item.id));
    await _save(next);
    return next;
  }

  Future<AdhkarProgress> resetAll() async {
    final next = AdhkarProgress(day: todayKey);
    await store.remove(key);
    return next;
  }

  Future<void> _save(AdhkarProgress progress) =>
      store.write(key, jsonEncode(progress.toJson()));
}
