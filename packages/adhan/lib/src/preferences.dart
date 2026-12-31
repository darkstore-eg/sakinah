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
/// and add a value here whose [soundResource] is that file name.
enum AdhanSound {
  full(
    id: 'full',
    labelAr: 'أذان — Aaqib Azeez',
    noteAr: 'قصّة ٢٨ ثانية للتنبيه، والكامل (١:٢٦) في المعاينة — CC0',
    soundResource: 'adhan_full_28s',
    previewResource: 'adhan_full_preview',
    groupAr: 'مؤذنون آخرون',
  ),
  asimJaved(
    id: 'asim_javed',
    labelAr: 'أذان — Asim Javed',
    noteAr: 'قصّة ٢٨ ثانية للتنبيه، والكامل (١:١٤) في المعاينة — CC0',
    soundResource: 'adhan_asim_28s',
    previewResource: 'adhan_asim_preview',
    groupAr: 'مؤذنون آخرون',
  ),
  andrewler(
    id: 'andrewler',
    labelAr: 'أذان — Andrewler',
    noteAr: 'قصّة ٢٨ ثانية — CC BY-SA 4.0',
    soundResource: 'adhan_andrewler_28s',
    groupAr: 'مؤذنون آخرون',
  ),
  hassan2(
    id: 'hassan2',
    labelAr: 'تسجيل ميداني — مسجد الحسن الثاني',
    noteAr: 'قصّة ٢٨ ثانية من تسجيل ميداني فيه صوت البحر والناس — CC BY-SA 4.0',
    soundResource: 'adhan_hassan2_28s',
    groupAr: 'تسجيلات ميدانية',
  ),
  aliMulla(
    id: 'ali_mulla',
    labelAr: 'أذان الحرم — علي أحمد ملا',
    noteAr: 'قصّة ٢٨ ثانية للتنبيه',
    soundResource: 'adhan_ali_mulla_28s',
    groupAr: 'الحرم المكي',
  ),
  farouk(
    id: 'farouk',
    labelAr: 'أذان — فاروق حضراوي',
    noteAr: 'قصّة ٢٨ ثانية للتنبيه',
    soundResource: 'adhan_farouk_28s',
    groupAr: 'مؤذنون آخرون',
  ),
  rifat(
    id: 'rifat',
    labelAr: 'أذان — محمد رفعت',
    noteAr: 'قصّة ٢٨ ثانية للتنبيه، والكامل في المعاينة',
    soundResource: 'adhan_rifat_28s',
    previewResource: 'adhan_rifat_preview',
    groupAr: 'مؤذنون آخرون',
  ),
  haramAbdulmalik(
    id: 'haram_abdulmalik',
    labelAr: 'أذان الحرم المكي — عبد الملك ملا',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_haram_abdulmalik_28s',
    groupAr: 'الحرم المكي',
  ),
  haramGhazi(
    id: 'haram_ghazi',
    labelAr: 'أذان الحرم المكي — غازي السعدون',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_haram_ghazi_28s',
    groupAr: 'الحرم المكي',
  ),
  haramFaisal(
    id: 'haram_faisal',
    labelAr: 'أذان الحرم المكي — فيصل النعمان',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_haram_faisal_28s',
    groupAr: 'الحرم المكي',
  ),
  nabawiRajab(
    id: 'nabawi_rajab',
    labelAr: 'أذان المسجد النبوي — حسين رجب',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_nabawi_rajab_28s',
    groupAr: 'المسجد النبوي',
  ),
  nabawiAfifi(
    id: 'nabawi_afifi',
    labelAr: 'أذان المسجد النبوي — حسين عفيفي',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_nabawi_afifi_28s',
    groupAr: 'المسجد النبوي',
  ),
  aqsaNaji(
    id: 'aqsa_naji',
    labelAr: 'أذان المسجد الأقصى — ناجي قزاز',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_aqsa_naji_28s',
    groupAr: 'المسجد الأقصى',
  ),
  nafis(
    id: 'nafis',
    labelAr: 'أذان — أحمد النفيس',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_nafis_28s',
    groupAr: 'مؤذنون آخرون',
  ),
  daghreeri(
    id: 'daghreeri',
    labelAr: 'أذان — حمد الدغريري',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_daghreeri_28s',
    groupAr: 'مؤذنون آخرون',
  ),
  hamdani(
    id: 'hamdani',
    labelAr: 'أذان — زهير الهمداني',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_hamdani_28s',
    groupAr: 'مؤذنون آخرون',
  ),
  zamil(
    id: 'zamil',
    labelAr: 'أذان — ماجد الزامل',
    noteAr: 'قصّة ٢٨ ثانية',
    soundResource: 'adhan_zamil_28s',
    groupAr: 'مؤذنون آخرون',
  ),
  chime(
    id: 'chime',
    labelAr: 'تنبيه قصير',
    noteAr: 'نغمة قصيرة، والإشعار بيفضل على الشاشة لحد ما تقفله',
    soundResource: 'adhan_chime',
  ),
  silent(
    id: 'silent',
    labelAr: 'صامت',
    noteAr: 'اهتزاز وإشعار ملء الشاشة من غير صوت',
    soundResource: null,
  ),
  custom(
    id: 'custom',
    labelAr: 'تسجيلي',
    noteAr: 'أذان سجلته بصوتك — بيتخزن على الموبايل وبس',
    soundResource: null,
  );

  const AdhanSound({
    required this.id,
    required this.labelAr,
    required this.noteAr,
    required this.soundResource,
    this.previewResource,
    this.groupAr = 'أخرى',
  });

  final String id;
  final String labelAr;
  final String noteAr;

  /// The file the notification channel plays, under
  /// `android/app/src/main/res/raw/` without the extension. Every sound is a
  /// 28 second cut: the channel is what rings at prayer time, and a full
  /// recording there would add megabytes to every install.
  final String? soundResource;

  /// The full recording, when one ships. Played by the app's own preview,
  /// never by the channel.
  final String? previewResource;

  /// The heading this sound sits under in the settings list. A flat list of
  /// twenty recitations is a wall; the mosques are how people look for one.
  final String groupAr;

  /// The ten second cut, when one ships: same file name with `_10s`.
  String? get tenSecondResource =>
      soundResource == null ? null : soundResource!.replaceAll('_28s', '_10s');

  bool get playsSound => soundResource != null;

  static AdhanSound fromId(Object? raw) => values.firstWhere(
        (sound) => sound.id == raw,
        orElse: () => AdhanSound.chime,
      );
}

/// How long the alert rings. Android plays a channel's sound to the end and
/// the app cannot cut it, so each length is its own file and its own
/// channel: ten seconds, the 28 second cut, or the full recording once it
/// has been downloaded.
enum AdhanDuration {
  ten(id: '10s', labelAr: '١٠ ثواني'),
  cut(id: '28s', labelAr: '٢٨ ثانية'),
  full(id: 'full', labelAr: 'الأذان كامل');

  const AdhanDuration({required this.id, required this.labelAr});

  final String id;
  final String labelAr;

  static AdhanDuration fromId(Object? raw) => values.firstWhere(
        (d) => d.id == raw,
        orElse: () => AdhanDuration.cut,
      );
}

final class AdhanPreferences {
  const AdhanPreferences({
    this.enabled = const <Prayer, bool>{},
    this.sound = AdhanSound.chime,
    this.customRecordingId,
    this.duration = AdhanDuration.cut,
  });

  final Map<Prayer, bool> enabled;
  final AdhanSound sound;

  /// The file name of the user's own recording, when [sound] is
  /// [AdhanSound.custom]. Null means there is nothing recorded yet, and the
  /// sound falls back to the bundled chime rather than going quiet.
  final String? customRecordingId;

  /// How long the alert rings.
  final AdhanDuration duration;

  bool isEnabled(Prayer prayer) => enabled[prayer] ?? false;

  List<Prayer> get enabledPrayers => [
        for (final prayer in adhanPrayers)
          if (isEnabled(prayer)) prayer,
      ];

  bool get anyEnabled => enabledPrayers.isNotEmpty;

  AdhanPreferences withPrayer(Prayer prayer, bool on) => AdhanPreferences(
        enabled: {...enabled, prayer: on},
        sound: sound,
        customRecordingId: customRecordingId,
        duration: duration,
      );

  AdhanPreferences withAll(bool on) => AdhanPreferences(
        enabled: {for (final prayer in adhanPrayers) prayer: on},
        sound: sound,
        customRecordingId: customRecordingId,
        duration: duration,
      );

  AdhanPreferences withSound(AdhanSound next) => AdhanPreferences(
        enabled: enabled,
        sound: next,
        customRecordingId: customRecordingId,
        duration: duration,
      );

  AdhanPreferences withDuration(AdhanDuration next) => AdhanPreferences(
        enabled: enabled,
        sound: sound,
        customRecordingId: customRecordingId,
        duration: next,
      );

  /// Saves the user's own recording as the sound. Passing null goes back to
  /// the bundled chime: a recording that was deleted must never leave the
  /// app pointing at a file that is not there.
  AdhanPreferences withRecording(String? recordingId) => AdhanPreferences(
        enabled: enabled,
        sound: recordingId == null ? AdhanSound.chime : AdhanSound.custom,
        customRecordingId: recordingId,
        duration: duration,
      );

  /// The sound actually played: a custom choice with no file is the chime.
  AdhanSound get effectiveSound =>
      sound == AdhanSound.custom && customRecordingId == null
          ? AdhanSound.chime
          : sound;

  /// Changes exactly when the scheduled set of notifications must change.
  String get signature => [
        for (final prayer in adhanPrayers)
          '${prayer.name}:${isEnabled(prayer)}',
        'sound:${effectiveSound.id}',
        'rec:${customRecordingId ?? ''}',
        'dur:${duration.id}',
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
        'customRecording': customRecordingId,
        'duration': duration.id,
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
    final recording = json['customRecording'];
    final sound = AdhanSound.fromId(json['sound']);
    return AdhanPreferences(
      enabled: parsed,
      // A stored "custom" with no file on record is the chime: the file may
      // have been cleared by the OS, and a missing sound must not fail.
      sound: sound == AdhanSound.custom && recording is! String
          ? AdhanSound.chime
          : sound,
      customRecordingId: recording is String ? recording : null,
      duration: AdhanDuration.fromId(json['duration']),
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
