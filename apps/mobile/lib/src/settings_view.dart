import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

/// The calculation methods this build offers, with what each one is.
/// These are exactly the methods `prayer_wiring` can compute
/// (`prayerConfigsByKey`); the Ramadan Isha variant of Umm al-Qura is
/// left out because it is seasonal, not a choice a user makes once.
const kCalculationMethods = <(String, String, String)>[
  (
    'egyptian_general_authority_of_survey',
    'الهيئة المصرية العامة للمساحة',
    '١٩.٥° / ١٧.٥° — الافتراضي في مصر',
  ),
  ('muslim_world_league', 'رابطة العالم الإسلامي', '١٨° / ١٧°'),
  ('karachi', 'جامعة العلوم الإسلامية — كراتشي', '١٨° / ١٨°'),
  ('umm_al_qura', 'أم القرى — مكة المكرمة', '١٨.٥° / المغرب + ٩٠ دقيقة'),
];

/// The Arabic label for a stored `configKey`, falling back to the key
/// itself so an unknown method shows something rather than nothing.
String methodLabel(String configKey) {
  for (final (id, label, _) in kCalculationMethods) {
    if (id == configKey) return label;
  }
  return configKey;
}

/// Hijri correction labels, in the order the model accepts them.
String hijriLabel(int days) => switch (days) {
  -1 => 'متأخر يوم',
  1 => 'متقدم يوم',
  _ => 'بدون تعديل',
};

/// What the advanced row says about the books search address: the host it
/// points at, or that the section is off. The full address is not shown in
/// the row; the field itself opens with it.
String booksServiceHostLabel(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return 'مقفولة';
  final host = Uri.tryParse(trimmed)?.host ?? '';
  return host.isEmpty ? trimmed : host;
}

/// What the settings screen shows for [settings] in [city].
SettingsValues settingsValuesFor({
  required AppSettings settings,
  required City city,
  String? appVersion,
  List<AdhanToggle> adhanToggles = const <AdhanToggle>[],
  String? adhanNote,
  String? booksServiceLabel,
  bool? notificationsAllowed,
  bool? exactAlarmsAllowed,
  List<SakinaChoice> adhanSounds = const <SakinaChoice>[],
  String? adhanSoundId,
  List<SakinaChoice> adhanDurations = const <SakinaChoice>[],
  String? adhanDurationId,
  String? downloadNote,
  String? customSoundLabel,
  String? importError,
  List<String> tafsirCredits = const <String>[],
}) => SettingsValues(
  cityName: city.nameAr,
  use24Hour: settings.use24Hour,
  arabicDigits: settings.arabicDigits,
  methodLabel: methodLabel(settings.configKey),
  madhabLabel: settings.madhab.labelAr,
  themeLabel: settings.theme.labelAr,
  textSizeLabel: settings.textSize.labelAr,
  hijriLabel: hijriLabel(settings.hijriAdjustmentDays),
  appVersion: appVersion,
  adhanToggles: adhanToggles,
  adhanNote: adhanNote,
  booksServiceLabel: booksServiceLabel,
  notificationsAllowed: notificationsAllowed,
  exactAlarmsAllowed: exactAlarmsAllowed,
  adhanSounds: adhanSounds,
  adhanSoundId: adhanSoundId,
  adhanDurations: adhanDurations,
  adhanDurationId: adhanDurationId,
  downloadNote: downloadNote,
  customSoundLabel: customSoundLabel,
  importError: importError,
  tafsirCredits: tafsirCredits,
);

/// The options behind each settings row.
List<SakinaChoice> choicesFor(SettingsField field) => switch (field) {
  SettingsField.method => [
    for (final (id, label, note) in kCalculationMethods)
      SakinaChoice(id: id, label: label, note: note),
  ],
  SettingsField.madhab => [
    for (final madhab in AsrMadhab.values)
      SakinaChoice(
        id: madhab.name,
        label: madhab.labelAr,
        note: madhab == AsrMadhab.hanafi
            ? 'العصر على مذهب الحنفي (الظل مرتين)'
            : 'العصر على مذهب الجمهور (الظل مرة)',
      ),
  ],
  SettingsField.theme => [
    for (final theme in ThemePreference.values)
      SakinaChoice(id: theme.name, label: theme.labelAr),
  ],
  SettingsField.textSize => [
    for (final size in TextSizePreference.values)
      SakinaChoice(id: size.name, label: size.labelAr),
  ],
  SettingsField.hijriAdjustment => const [
    SakinaChoice(id: '-1', label: 'متأخر يوم', note: 'لو التقويم عندك بيسبق'),
    SakinaChoice(id: '0', label: 'بدون تعديل'),
    SakinaChoice(id: '1', label: 'متقدم يوم', note: 'لو التقويم عندك بيتأخر'),
  ],
  SettingsField.city => const [],
  // The books address is typed, not picked: it opens a text field, and a
  // list of choices here would be an empty screen.
  SettingsField.booksService => const [],
};

/// [settings] with the row [field] set to the picked option [id].
///
/// An id that is not one of the offered options leaves the record
/// untouched rather than storing something the app cannot apply.
AppSettings applyChoice(SettingsField field, String id, AppSettings settings) =>
    switch (field) {
      SettingsField.method =>
        kCalculationMethods.any((m) => m.$1 == id)
            ? settings.copyWith(configKey: id)
            : settings,
      SettingsField.madhab => settings.copyWith(
        madhab: AsrMadhab.values.where((m) => m.name == id).firstOrNull,
      ),
      SettingsField.theme => settings.copyWith(
        theme: ThemePreference.values.where((t) => t.name == id).firstOrNull,
      ),
      SettingsField.textSize => settings.copyWith(
        textSize: TextSizePreference.values
            .where((t) => t.name == id)
            .firstOrNull,
      ),
      SettingsField.hijriAdjustment => settings.copyWith(
        hijriAdjustmentDays: int.tryParse(id),
      ),
      SettingsField.city => settings,
      SettingsField.booksService => settings,
    };

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
