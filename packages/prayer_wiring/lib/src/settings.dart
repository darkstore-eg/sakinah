/// User settings the app persists, and the store that keeps them.
///
/// The model is plain data and the store is an interface, so the app can
/// swap shared_preferences in and tests can use [MemorySettingsStore].
/// Defaults are what an Egyptian user expects on first launch: Cairo,
/// 12-hour clock, Arabic-Indic digits, Egyptian General Authority of
/// Survey, Asr by the majority (jomhoor) rule.
///
/// Every field here is a setting the app actually applies: nothing is
/// stored "for later". A field that no screen can change, or that no
/// screen reads, does not belong in this record.
library;

import 'package:sakina_prayer_logic/prayer_logic.dart';

/// The prayers that have an adhan. Sunrise is shown in the list but is
/// not a prayer, so it never gets an adhan notification.
const kAdhanPrayers = <Prayer>[
  Prayer.fajr,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];

/// How the Asr time is computed. `asrFactor` is the shadow multiplier
/// `PrayerConfig` already models: 1 is the majority (Shafi'i, Maliki,
/// Hanbali), 2 is the Hanafi rule.
enum AsrMadhab {
  majority(1, 'الجمهور (شافعي/مالكي/حنبلي)'),
  hanafi(2, 'الحنفي');

  const AsrMadhab(this.asrFactor, this.labelAr);

  final int asrFactor;
  final String labelAr;
}

/// Light, dark, or whatever the phone is set to.
enum ThemePreference {
  system('حسب النظام'),
  light('فاتح'),
  dark('داكن');

  const ThemePreference(this.labelAr);

  final String labelAr;
}

/// One text size for the whole app, prayer list and reading view
/// included. The factor multiplies the phone's own font scale, so a
/// user who already enlarged text in system settings keeps that.
enum TextSizePreference {
  small('صغير', 0.9),
  normal('عادي', 1.0),
  large('كبير', 1.15),
  extraLarge('كبير جدًا', 1.3);

  const TextSizePreference(this.labelAr, this.scale);

  final String labelAr;
  final double scale;
}

/// What the phone does when the adhan notification fires. This app
/// ships no adhan audio file (the recitation is not licensed for that
/// yet), so "sound" means the phone's own notification sound.
enum AdhanAlert {
  soundAndVibration('صوت واهتزاز'),
  vibrationOnly('اهتزاز فقط'),
  silent('إشعار صامت');

  const AdhanAlert(this.labelAr);

  final String labelAr;
}

/// Everything the app keeps between launches.
final class AppSettings {
  const AppSettings({
    this.cityId = kDefaultCityId,
    this.use24Hour = false,
    this.arabicDigits = true,
    this.configKey = 'egyptian_general_authority_of_survey',
    this.madhab = AsrMadhab.majority,
    this.theme = ThemePreference.system,
    this.textSize = TextSizePreference.normal,
    this.hijriAdjustmentDays = 0,
    this.adhanPrayers = const <Prayer>{},
    this.adhanAlert = AdhanAlert.soundAndVibration,
  });

  final String cityId;
  final bool use24Hour;
  final bool arabicDigits;

  /// Calculation method, mapped to a `PrayerConfig` by
  /// `prayerConfigForKey` in this package.
  final String configKey;

  final AsrMadhab madhab;
  final ThemePreference theme;
  final TextSizePreference textSize;

  /// Hijri date correction in days, -1..+1. `HijriDate.fromGregorian`
  /// asserts that range, so this is clamped rather than trusted.
  final int hijriAdjustmentDays;

  /// Which prayers notify. Empty means notifications are off.
  final Set<Prayer> adhanPrayers;

  final AdhanAlert adhanAlert;

  /// True when at least one prayer notifies.
  bool get adhanOn => adhanPrayers.isNotEmpty;

  bool adhanOnFor(Prayer prayer) => adhanPrayers.contains(prayer);

  AppSettings copyWith({
    String? cityId,
    bool? use24Hour,
    bool? arabicDigits,
    String? configKey,
    AsrMadhab? madhab,
    ThemePreference? theme,
    TextSizePreference? textSize,
    int? hijriAdjustmentDays,
    Set<Prayer>? adhanPrayers,
    AdhanAlert? adhanAlert,
  }) => AppSettings(
    cityId: cityId ?? this.cityId,
    use24Hour: use24Hour ?? this.use24Hour,
    arabicDigits: arabicDigits ?? this.arabicDigits,
    configKey: configKey ?? this.configKey,
    madhab: madhab ?? this.madhab,
    theme: theme ?? this.theme,
    textSize: textSize ?? this.textSize,
    hijriAdjustmentDays: clampHijriAdjustment(
      hijriAdjustmentDays ?? this.hijriAdjustmentDays,
    ),
    adhanPrayers: adhanPrayers ?? this.adhanPrayers,
    adhanAlert: adhanAlert ?? this.adhanAlert,
  );

  /// This record with [prayer]'s notification flipped on or off.
  AppSettings withAdhan(Prayer prayer, {required bool on}) {
    final next = {...adhanPrayers};
    if (on) {
      next.add(prayer);
    } else {
      next.remove(prayer);
    }
    return copyWith(adhanPrayers: next);
  }

  Map<String, Object?> toJson() => {
    'cityId': cityId,
    'use24Hour': use24Hour,
    'arabicDigits': arabicDigits,
    'configKey': configKey,
    'madhab': madhab.name,
    'theme': theme.name,
    'textSize': textSize.name,
    'hijriAdjustmentDays': hijriAdjustmentDays,
    'adhanPrayers': [for (final p in adhanPrayers) p.name],
    'adhanAlert': adhanAlert.name,
  };

  /// Reads stored settings, ignoring values of the wrong type instead of
  /// throwing on a corrupted or older entry. Missing keys keep the
  /// default, so a record saved by an older build keeps working.
  static AppSettings fromJson(Map<String, Object?> json) {
    const fallback = AppSettings();
    final cityId = json['cityId'];
    final use24Hour = json['use24Hour'];
    final arabicDigits = json['arabicDigits'];
    final configKey = json['configKey'];
    final adjustment = json['hijriAdjustmentDays'];
    return AppSettings(
      cityId: cityId is String && cityId.isNotEmpty ? cityId : fallback.cityId,
      use24Hour: use24Hour is bool ? use24Hour : fallback.use24Hour,
      arabicDigits: arabicDigits is bool ? arabicDigits : fallback.arabicDigits,
      configKey: configKey is String ? configKey : fallback.configKey,
      madhab: _byName(AsrMadhab.values, json['madhab']) ?? fallback.madhab,
      theme: _byName(ThemePreference.values, json['theme']) ?? fallback.theme,
      textSize:
          _byName(TextSizePreference.values, json['textSize']) ??
          fallback.textSize,
      hijriAdjustmentDays: adjustment is int
          ? clampHijriAdjustment(adjustment)
          : fallback.hijriAdjustmentDays,
      adhanPrayers: _prayersFromJson(json['adhanPrayers']),
      adhanAlert:
          _byName(AdhanAlert.values, json['adhanAlert']) ?? fallback.adhanAlert,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.cityId == cityId &&
      other.use24Hour == use24Hour &&
      other.arabicDigits == arabicDigits &&
      other.configKey == configKey &&
      other.madhab == madhab &&
      other.theme == theme &&
      other.textSize == textSize &&
      other.hijriAdjustmentDays == hijriAdjustmentDays &&
      other.adhanAlert == adhanAlert &&
      other.adhanPrayers.length == adhanPrayers.length &&
      other.adhanPrayers.containsAll(adhanPrayers);

  @override
  int get hashCode => Object.hash(
    cityId,
    use24Hour,
    arabicDigits,
    configKey,
    madhab,
    theme,
    textSize,
    hijriAdjustmentDays,
    adhanAlert,
    Object.hashAllUnordered(adhanPrayers),
  );

  @override
  String toString() =>
      'AppSettings(city: $cityId, use24Hour: $use24Hour, '
      'arabicDigits: $arabicDigits, config: $configKey, madhab: ${madhab.name}, '
      'theme: ${theme.name}, textSize: ${textSize.name}, '
      'hijri: $hijriAdjustmentDays, adhan: ${adhanPrayers.length} prayers, '
      'alert: ${adhanAlert.name})';
}

/// The Hijri correction the model accepts: `HijriDate.fromGregorian`
/// asserts -1..+1 and would otherwise throw on a corrupted record.
int clampHijriAdjustment(int days) => days < -1 ? -1 : (days > 1 ? 1 : days);

T? _byName<T extends Enum>(List<T> values, Object? name) {
  if (name is! String) return null;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}

Set<Prayer> _prayersFromJson(Object? raw) {
  if (raw is! List) return const <Prayer>{};
  final out = <Prayer>{};
  for (final item in raw) {
    if (item is! String) continue;
    for (final prayer in kAdhanPrayers) {
      if (prayer.name == item) out.add(prayer);
    }
  }
  return out;
}

/// Where [AppSettings] lives between launches.
abstract interface class SettingsStore {
  /// Stored settings, or null when nothing was saved yet.
  Future<AppSettings?> load();

  Future<void> save(AppSettings settings);
}

/// In-memory store: the default in tests, and what a platform without
/// persistence falls back to.
final class MemorySettingsStore implements SettingsStore {
  MemorySettingsStore([this._settings]);

  AppSettings? _settings;

  @override
  Future<AppSettings?> load() async => _settings;

  @override
  Future<void> save(AppSettings settings) async => _settings = settings;
}

/// The city a settings record points at, falling back to the default city
/// when the stored id is not in the shipped pack.
City cityForSettings(AppSettings settings) =>
    cityById(settings.cityId) ?? cityById(kDefaultCityId)!;

/// Turns a settings record into the strings the screens show.
///
/// One object, built once from [AppSettings], is what the clock and the
/// Hijri line are both formatted through: the digit setting is read here
/// and nowhere else, so the two cannot drift apart.
final class DisplayFormat {
  const DisplayFormat({this.use24Hour = false, this.arabicDigits = true});

  factory DisplayFormat.fromSettings(AppSettings settings) => DisplayFormat(
    use24Hour: settings.use24Hour,
    arabicDigits: settings.arabicDigits,
  );

  final bool use24Hour;
  final bool arabicDigits;

  /// Any number shown to the user: same digit setting as the times.
  String digits(String value) =>
      arabicDigits ? toArabicIndicDigits(value) : value;

  /// A prayer time, e.g. `٥:١٨ ص` or `٠٥:١٨`.
  String clock(int minutesFromMidnight) => formatPrayerClock(
    minutesFromMidnight,
    use24Hour: use24Hour,
    arabicDigits: arabicDigits,
  );

  /// The Hijri line under the app title, e.g. `٢١ رجب ١٤٤٨ هـ`.
  String hijri(HijriDate date) =>
      formatHijriLabel(date, arabicDigits: arabicDigits);
}
