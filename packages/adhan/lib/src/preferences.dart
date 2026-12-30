/// Which prayers the user asked to be notified for.
library;

import 'dart:convert';

import 'package:sakina_prayer_logic/prayer_logic.dart';

import 'store.dart';

/// Sunrise is shown in the app but is not a prayer, so it never gets a
/// notification.
const adhanPrayers = <Prayer>[
  Prayer.fajr,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];

String prayerLabelAr(Prayer prayer) => switch (prayer) {
      Prayer.fajr => 'الفجر',
      Prayer.sunrise => 'الشروق',
      Prayer.dhuhr => 'الظهر',
      Prayer.asr => 'العصر',
      Prayer.maghrib => 'المغرب',
      Prayer.isha => 'العشاء',
    };

final class AdhanPreferences {
  const AdhanPreferences({this.enabled = const <Prayer, bool>{}});

  final Map<Prayer, bool> enabled;

  bool isEnabled(Prayer prayer) => enabled[prayer] ?? false;

  List<Prayer> get enabledPrayers => [
        for (final prayer in adhanPrayers)
          if (isEnabled(prayer)) prayer,
      ];

  bool get anyEnabled => enabledPrayers.isNotEmpty;

  AdhanPreferences withPrayer(Prayer prayer, bool on) => AdhanPreferences(
        enabled: {...enabled, prayer: on},
      );

  AdhanPreferences withAll(bool on) => AdhanPreferences(
        enabled: {for (final prayer in adhanPrayers) prayer: on},
      );

  /// Changes exactly when the scheduled set of notifications must change.
  String get signature => [
        for (final prayer in adhanPrayers)
          '${prayer.name}:${isEnabled(prayer)}',
      ].join(',');

  /// Short line for the settings row.
  String get summaryAr {
    if (!anyEnabled) return 'مقفول';
    final names = enabledPrayers.map(prayerLabelAr).join('، ');
    return names;
  }

  Map<String, Object?> toJson() => {
        'enabled': {
          for (final entry in enabled.entries) entry.key.name: entry.value,
        },
      };

  factory AdhanPreferences.fromJson(Map<String, Object?> json) {
    final raw = json['enabled'];
    final parsed = <Prayer, bool>{};
    if (raw is Map) {
      for (final prayer in adhanPrayers) {
        final value = raw[prayer.name];
        if (value is bool) parsed[prayer] = value;
      }
    }
    return AdhanPreferences(enabled: parsed);
  }
}

/// Persists the switches. One JSON string, so a new prayer needs no
/// migration.
final class AdhanPreferencesStore {
  AdhanPreferencesStore({
    required this.store,
    this.key = 'sakina.adhan.preferences.v1',
  });

  final KeyValueStore store;
  final String key;

  Future<AdhanPreferences> load() async {
    final raw = await store.read(key);
    if (raw == null || raw.isEmpty) return const AdhanPreferences();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const AdhanPreferences();
      return AdhanPreferences.fromJson(decoded.cast<String, Object?>());
    } on FormatException {
      return const AdhanPreferences();
    }
  }

  Future<void> save(AdhanPreferences preferences) =>
      store.write(key, jsonEncode(preferences.toJson()));
}
