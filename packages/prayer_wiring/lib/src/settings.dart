/// User settings the app persists, and the store that keeps them.
///
/// The model is plain data and the store is an interface, so the app can
/// swap shared_preferences in and tests can use [MemorySettingsStore].
/// Defaults are what an Egyptian user expects on first launch: Cairo,
/// 12-hour clock, Arabic-Indic digits.
library;

import 'package:sakina_prayer_logic/prayer_logic.dart';

/// Everything the app keeps between launches (phase 00: city and clock).
final class AppSettings {
  const AppSettings({
    this.cityId = kDefaultCityId,
    this.use24Hour = false,
    this.arabicDigits = true,
    this.configKey = 'egyptian_general_authority_of_survey',
  });

  final String cityId;
  final bool use24Hour;
  final bool arabicDigits;
  final String configKey;

  AppSettings copyWith({
    String? cityId,
    bool? use24Hour,
    bool? arabicDigits,
    String? configKey,
  }) => AppSettings(
    cityId: cityId ?? this.cityId,
    use24Hour: use24Hour ?? this.use24Hour,
    arabicDigits: arabicDigits ?? this.arabicDigits,
    configKey: configKey ?? this.configKey,
  );

  Map<String, Object?> toJson() => {
    'cityId': cityId,
    'use24Hour': use24Hour,
    'arabicDigits': arabicDigits,
    'configKey': configKey,
  };

  /// Reads stored settings, ignoring values of the wrong type instead of
  /// throwing on a corrupted or older entry. Missing keys keep the
  /// default.
  static AppSettings fromJson(Map<String, Object?> json) {
    const fallback = AppSettings();
    final cityId = json['cityId'];
    final use24Hour = json['use24Hour'];
    final arabicDigits = json['arabicDigits'];
    final configKey = json['configKey'];
    return AppSettings(
      cityId: cityId is String && cityId.isNotEmpty ? cityId : fallback.cityId,
      use24Hour: use24Hour is bool ? use24Hour : fallback.use24Hour,
      arabicDigits: arabicDigits is bool ? arabicDigits : fallback.arabicDigits,
      configKey: configKey is String ? configKey : fallback.configKey,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.cityId == cityId &&
      other.use24Hour == use24Hour &&
      other.arabicDigits == arabicDigits &&
      other.configKey == configKey;

  @override
  int get hashCode => Object.hash(cityId, use24Hour, arabicDigits, configKey);

  @override
  String toString() =>
      'AppSettings(city: $cityId, use24Hour: $use24Hour, '
      'arabicDigits: $arabicDigits, config: $configKey)';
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
