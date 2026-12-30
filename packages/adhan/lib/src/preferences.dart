/// Which prayers the user asked to be notified for, and with which sound.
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

/// The sound an adhan notification plays.
///
/// Android does not let an app change the sound of a notification channel
/// that already exists, so the sound is part of the channel id: choosing
/// another sound creates another channel, and the old one is left behind
/// unused. That is why the id, not the label, is what gets stored.
///
/// The full adhan is a real recording: Aaqib Azeez, CC0, Wikimedia
/// Commons, stored as `apps/mobile/android/app/src/main/res/raw/
/// adhan_full.mp3`. A cut of the same recording under 30 seconds is kept at
/// `apps/mobile/assets/audio/adhan_28s.wav` for iOS, which refuses a longer
/// notification sound; it is not bundled yet because there is no iOS target.
/// Adding another recording is a data change: drop the file into `res/raw/`
/// and add a value here whose [rawResource] is that file name.
enum AdhanSound {
  full(
    id: 'full',
    labelAr: 'أذان كامل',
    noteAr: 'التسجيل الكامل (١:٢٦) — الأقرب لصوت الأذان في المسجد',
    rawResource: 'adhan_full',
  ),
  chime(
    id: 'chime',
    labelAr: 'تنبيه قصير',
    noteAr: 'نغمة قصيرة، والإشعار بيفضل على الشاشة لحد ما تقفله',
    rawResource: 'adhan_chime',
  ),
  silent(
    id: 'silent',
    labelAr: 'صامت',
    noteAr: 'اهتزاز وإشعار ملء الشاشة من غير صوت',
    rawResource: null,
  );

  const AdhanSound({
    required this.id,
    required this.labelAr,
    required this.noteAr,
    required this.rawResource,
  });

  final String id;
  final String labelAr;
  final String noteAr;

  /// File name under `android/app/src/main/res/raw/` without the extension.
  final String? rawResource;

  bool get playsSound => rawResource != null;

  static AdhanSound fromId(Object? raw) => values.firstWhere(
        (sound) => sound.id == raw,
        orElse: () => AdhanSound.chime,
      );
}

final class AdhanPreferences {
  const AdhanPreferences({
    this.enabled = const <Prayer, bool>{},
    this.sound = AdhanSound.chime,
  });

  final Map<Prayer, bool> enabled;
  final AdhanSound sound;

  bool isEnabled(Prayer prayer) => enabled[prayer] ?? false;

  List<Prayer> get enabledPrayers => [
        for (final prayer in adhanPrayers)
          if (isEnabled(prayer)) prayer,
      ];

  bool get anyEnabled => enabledPrayers.isNotEmpty;

  AdhanPreferences withPrayer(Prayer prayer, bool on) => AdhanPreferences(
        enabled: {...enabled, prayer: on},
        sound: sound,
      );

  AdhanPreferences withAll(bool on) => AdhanPreferences(
        enabled: {for (final prayer in adhanPrayers) prayer: on},
        sound: sound,
      );

  AdhanPreferences withSound(AdhanSound next) => AdhanPreferences(
        enabled: enabled,
        sound: next,
      );

  /// Changes exactly when the scheduled set of notifications must change.
  String get signature => [
        for (final prayer in adhanPrayers)
          '${prayer.name}:${isEnabled(prayer)}',
        'sound:${sound.id}',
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
        'sound': sound.id,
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
    return AdhanPreferences(
      enabled: parsed,
      sound: AdhanSound.fromId(json['sound']),
    );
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
