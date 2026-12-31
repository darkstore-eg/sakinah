import 'package:material_ui/material_ui.dart';

import 'app_name.dart';
import 'bixel_credit.dart';
import 'components.dart';
import 'tokens.dart';

/// A row in the settings screen that opens a list of choices.
enum SettingsField {
  city,
  method,
  madhab,
  theme,
  textSize,
  hijriAdjustment,
}

/// One prayer's notification switch.
class AdhanToggle {
  const AdhanToggle({required this.id, required this.name, required this.on});
  final String id;
  final String name;
  final bool on;
}

/// One of the two adhkar reminders: its switch, and the time it fires.
///
/// The label is built by the app, because only the app knows the city's
/// prayer times: the row says «بعد الفجر بساعة — ٠٥:١٢» and never guesses.
class AdhkarReminderRow {
  const AdhkarReminderRow({
    required this.title,
    required this.on,
    required this.timeLabel,
    this.onToggle,
    this.onTime,
  });

  final String title;
  final bool on;

  /// The time it fires at, as the app formats it, or the default it follows.
  final String timeLabel;

  final void Function(bool on)? onToggle;

  /// Opens the time picker. Null leaves the time as text.
  final VoidCallback? onTime;
}

/// The "update the app" row: what the last check found, and the one button
/// that acts on it.
///
/// The app owns the check, the download and the install; this only shows
/// where it got to. [progress] is 0..1 while a download is running.
class UpdateRow {
  const UpdateRow({
    required this.status,
    this.detail,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.progress,
    this.busy = false,
  });

  final String status;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final double? progress;

  /// True while a check or a download is running: the row shows the work
  /// instead of offering the button again.
  final bool busy;
}

/// Everything the settings screen shows. The app maps its own settings
/// record onto this, so this package keeps no opinion about where the
/// values come from or how they are stored.
class SettingsValues {
  const SettingsValues({
    required this.cityName,
    required this.use24Hour,
    required this.arabicDigits,
    required this.methodLabel,
    required this.madhabLabel,
    required this.themeLabel,
    required this.textSizeLabel,
    required this.hijriLabel,
    this.adhanToggles = const <AdhanToggle>[],
    this.adhanNote,
    this.notificationsAllowed,
    this.exactAlarmsAllowed,
    this.adhanSounds = const <SakinaChoice>[],
    this.customSoundLabel,
    this.importError,
    this.adhanSoundId,
    this.adhanDurations = const <SakinaChoice>[],
    this.adhanDurationId,
    this.downloadNote,
    this.appVersion,
    this.adhkarReminders = const <AdhkarReminderRow>[],
    this.onOpenTasbih,
    this.update,
    this.booksServiceLabel,
    this.tafsirCredits = const <String>[],
  });

  final String cityName;
  final bool use24Hour;
  final bool arabicDigits;
  final String methodLabel;
  final String madhabLabel;
  final String themeLabel;
  final String textSizeLabel;
  final String hijriLabel;

  /// The per-prayer switches. Empty means the adhan section has no owner in
  /// this build yet, and the screen says so instead of showing switches
  /// that store a value nothing reads.
  final List<AdhanToggle> adhanToggles;

  /// One line under the notification switches, for a state the user has
  /// to know about (permission refused, alerts only while the app is
  /// open). Null when there is nothing to say.
  final String? adhanNote;

  /// Whether the OS lets this app post notifications, and whether it
  /// lets it use exact alarms. Null while the answer is still being read,
  /// so the row says "checking" instead of guessing.
  final bool? notificationsAllowed;
  final bool? exactAlarmsAllowed;

  /// The sounds the user can pick, and the one stored now.
  final List<SakinaChoice> adhanSounds;
  final String? adhanSoundId;

  /// How long the alert rings: ten seconds, a cut, or the whole adhan.
  final List<SakinaChoice> adhanDurations;
  final String? adhanDurationId;

  /// What the download of a full recording is doing, when one is running
  /// or when it failed. Null when there is nothing to say.
  final String? downloadNote;

  /// The name of the user's own sound, when there is one.
  final String? customSoundLabel;

  /// Why the last import was refused, when it was.
  final String? importError;

  final String? appVersion;

  /// The morning and evening adhkar reminders. Empty in a build with no
  /// notification wiring: the section then has nothing to show.
  final List<AdhkarReminderRow> adhkarReminders;

  /// Opens the misbaha. Null leaves the row out: a row that opens nothing
  /// is worse than no row.
  final VoidCallback? onOpenTasbih;

  /// What the update row shows. Null in a build with no update check (the
  /// web build), and the row is left out.
  final UpdateRow? update;

  /// What the advanced group says about the books search address, or null
  /// when this build has no such group (the web build has no settings
  /// store to keep an address in).
  final String? booksServiceLabel;

  /// One line per tafsir the build can show: who wrote it, where the text
  /// came from, and its terms. Read from the text's own record, so a tafsir
  /// that arrives as a pack is credited without a code change.
  final List<String> tafsirCredits;
}

/// Settings, grouped so a user can find a thing without scrolling a wall of
/// rows: prayer and its alerts, the sound of the alert, the adhkar, the app
/// itself, then who made it.
///
/// Every row here changes something the app applies immediately; a row that
/// cannot work yet carries [NotReadyBadge] instead of a chevron, and a row
/// whose action fails says so when it is tapped.
class SakinaSettingsScreen extends StatelessWidget {
  const SakinaSettingsScreen({
    super.key,
    required this.values,
    this.onFieldTap,
    this.onClockToggle,
    this.onDigitsToggle,
    this.onAdhanToggle,
    this.onAdhanSound,
    this.onPreviewAdhanSound,
    this.onAdhanDuration,
    this.onRecordAdhan,
    this.onImportAdhan,
    this.onTestAdhan,
    this.onOpenNotificationSettings,
    this.onOpenBatterySettings,
    this.onRequestExactAlarms,
    this.onOpenBixel,
    this.onOpenFacebook,
    this.onOpenSupport,
    this.onOpenPrivacy,
    this.onOpenTerms,
    this.onContactDeveloper,
    this.onContribute,
    this.onOpenLibrary,
  });

  final SettingsValues values;
  final void Function(SettingsField field)? onFieldTap;
  final VoidCallback? onClockToggle;
  final VoidCallback? onDigitsToggle;
  final void Function(String prayerId, bool on)? onAdhanToggle;
  final void Function(String soundId)? onAdhanSound;

  /// Called with the chosen duration id: `10s`, `28s` or `full`.
  final void Function(String durationId)? onAdhanDuration;
  final void Function(String soundId)? onPreviewAdhanSound;
  final VoidCallback? onRecordAdhan;
  final VoidCallback? onImportAdhan;
  final VoidCallback? onTestAdhan;
  final VoidCallback? onOpenNotificationSettings;
  final VoidCallback? onOpenBatterySettings;
  final VoidCallback? onRequestExactAlarms;
  final VoidCallback? onOpenBixel;

  /// Opens the studio's Facebook page.
  final VoidCallback? onOpenFacebook;
  final VoidCallback? onOpenSupport;

  /// Opens the privacy policy. Null leaves the row out.
  final VoidCallback? onOpenPrivacy;

  /// Opens the terms of use. Null leaves the row out.
  final VoidCallback? onOpenTerms;

  /// Opens a message to the developer. Null leaves the row out.
  final VoidCallback? onContactDeveloper;

  /// Opens a message about contributing. Null leaves the row out.
  final VoidCallback? onContribute;

  /// Opens «المكتبة»: the content packs, their sizes and their state. Null
  /// in a build with no packs, and the section is then not shown at all.
  final VoidCallback? onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            SakinaSpacing.page,
            SakinaSpacing.lg,
            SakinaSpacing.page,
            SakinaSpacing.xl,
          ),
          children: [
            Row(
              children: [
                Expanded(child: Text('الإعدادات', style: SakinaType.title)),
                if (values.appVersion != null)
                  Text(
                    'v${values.appVersion}',
                    style: SakinaType.caption.copyWith(color: palette.muted),
                  ),
              ],
            ),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              'أصوات الأذان:',
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
            for (final credit in const [
              'Aaqib Azeez — CC0 (ويكيميديا كومنز)',
              'Asim Javed — CC0',
              'Andrewler — CC BY-SA 4.0، مقصوص '
                  '(creativecommons.org/licenses/by-sa/4.0)',
              'تسجيل ميداني: Fraguando — CC BY-SA 4.0، مقصوص '
                  '(creativecommons.org/licenses/by-sa/4.0)',
              'تسجيلات أذان: الجمهرة للمحتوى الإسلامي (islamhouse.com)',
            ])
              Text(
                credit,
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              'تلاوات القرآن:',
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
            Text(
              'mp3quran.net — بثّ وتنزيل، والصوت من سيرفراتهم مباشرة',
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
            const SizedBox(height: SakinaSpacing.lg),

            // ---- الصلاة والتنبيهات -------------------------------------
            const SectionTitle('الصلاة والتنبيهات'),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
              child: Column(
                children: [
                  _row(
                    context,
                    Icons.location_on_outlined,
                    'المدينة',
                    values.cityName,
                    onTap: _field(SettingsField.city),
                  ),
                  _row(
                    context,
                    Icons.calculate_outlined,
                    'طريقة الحساب',
                    values.methodLabel,
                    onTap: _field(SettingsField.method),
                  ),
                  _row(
                    context,
                    Icons.balance_outlined,
                    'المذهب (العصر)',
                    values.madhabLabel,
                    onTap: _field(SettingsField.madhab),
                  ),
                  _row(
                    context,
                    Icons.event_outlined,
                    'التاريخ الهجري',
                    values.hijriLabel,
                    onTap: _field(SettingsField.hijriAdjustment),
                  ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.md),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.xs),
              child: Column(
                children: [
                  if (values.adhanToggles.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(SakinaSpacing.md),
                      child: Text(
                        'تنبيه الأذان مش موصول في النسخة دي.',
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ),
                  for (final toggle in values.adhanToggles)
                    SwitchListTile(
                      minTileHeight: SakinaSpacing.minTouch,
                      title: Text(toggle.name, style: SakinaType.body),
                      value: toggle.on,
                      onChanged: onAdhanToggle == null
                          ? null
                          : (on) => onAdhanToggle!(toggle.id, on),
                    ),
                  if (values.adhanNote != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        SakinaSpacing.md,
                        0,
                        SakinaSpacing.md,
                        SakinaSpacing.md,
                      ),
                      child: Text(
                        values.adhanNote!,
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.md),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.xs),
              child: Column(
                children: [
                  _stateRow(
                    context,
                    icon: Icons.notifications_active_outlined,
                    title: 'إذن الإشعارات',
                    state: values.notificationsAllowed,
                    allowedLabel: 'مسموح',
                    deniedLabel: 'مقفول',
                    actionLabel: 'افتح',
                    onAction: onOpenNotificationSettings,
                  ),
                  _stateRow(
                    context,
                    icon: Icons.alarm_outlined,
                    title: 'المنبه الدقيق',
                    state: values.exactAlarmsAllowed,
                    allowedLabel: 'مسموح',
                    deniedLabel: 'بيتأخر دقايق',
                    actionLabel: 'اسمح',
                    onAction: onRequestExactAlarms,
                  ),
                  ListTile(
                    minTileHeight: SakinaSpacing.minTouch,
                    leading: Icon(
                      Icons.battery_alert_outlined,
                      color: palette.green,
                    ),
                    title: Text('تحسين البطارية', style: SakinaType.body),
                    subtitle: Text(
                      'شاومي وأوبو وسامسونج بيقفلوا التطبيق في الخلفية. '
                      'اسمح له يشتغل من غير قيود.',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                    trailing: TextButton(
                      onPressed: onOpenBatterySettings,
                      child: const Text('افتح'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.lg),

            // ---- الصوت ------------------------------------------------
            const SectionTitle('الصوت'),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.xs),
              child: Column(
                children: [
                  if (values.adhanSounds.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        SakinaSpacing.md,
                        SakinaSpacing.sm,
                        SakinaSpacing.md,
                        0,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          'صوت التنبيه',
                          style: SakinaType.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ),
                    ),
                    for (var i = 0; i < values.adhanSounds.length; i++)
                      ...() {
                        final sound = values.adhanSounds[i];
                        final previous =
                            i == 0 ? null : values.adhanSounds[i - 1].group;
                        final tiles = <Widget>[];
                        if (sound.group != null && sound.group != previous) {
                          tiles.add(
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                SakinaSpacing.md,
                                SakinaSpacing.sm,
                                SakinaSpacing.md,
                                0,
                              ),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  sound.group!,
                                  style: SakinaType.caption.copyWith(
                                    color: palette.green,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }
                        tiles.add(
                          ListTile(
                            minTileHeight: SakinaSpacing.minTouch,
                            title: Text(sound.label, style: SakinaType.body),
                            subtitle: sound.note == null
                                ? null
                                : Text(
                                    sound.note!,
                                    style: SakinaType.caption.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                            trailing: sound.id == values.adhanSoundId
                                ? Icon(Icons.check_circle, color: palette.green)
                                : const Icon(Icons.circle_outlined),
                            onTap: onAdhanSound == null
                                ? null
                                : () {
                                    onAdhanSound!(sound.id);
                                    onPreviewAdhanSound?.call(sound.id);
                                  },
                          ),
                        );
                        return tiles;
                      }(),
                    const Divider(height: 1),
                  ],
                  if (values.adhanDurations.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        SakinaSpacing.md,
                        SakinaSpacing.sm,
                        SakinaSpacing.md,
                        0,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          'مدة التنبيه',
                          style: SakinaType.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ),
                    ),
                    for (final duration in values.adhanDurations)
                      ListTile(
                        minTileHeight: SakinaSpacing.minTouch,
                        title: Text(duration.label, style: SakinaType.body),
                        subtitle: duration.note == null
                            ? null
                            : Text(
                                duration.note!,
                                style: SakinaType.caption.copyWith(
                                  color: palette.muted,
                                ),
                              ),
                        trailing: duration.id == values.adhanDurationId
                            ? Icon(Icons.check_circle, color: palette.green)
                            : const Icon(Icons.circle_outlined),
                        onTap: onAdhanDuration == null
                            ? null
                            : () => onAdhanDuration!(duration.id),
                      ),
                    if (values.downloadNote != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          SakinaSpacing.md,
                          0,
                          SakinaSpacing.md,
                          SakinaSpacing.sm,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            values.downloadNote!,
                            style: SakinaType.caption.copyWith(
                              color: palette.green,
                            ),
                          ),
                        ),
                      ),
                    const Divider(height: 1),
                  ],
                  ListTile(
                    minTileHeight: SakinaSpacing.minTouch,
                    leading:
                        Icon(Icons.mic_none_outlined, color: palette.green),
                    title: Text('سجّل أذانك', style: SakinaType.body),
                    subtitle: Text(
                      values.customSoundLabel == null
                          ? 'سجّل بصوتك واستخدمه في التنبيه — بيتخزن على الموبايل بس'
                          : 'عندك: ${values.customSoundLabel}',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                    trailing: TextButton(
                      onPressed: onRecordAdhan,
                      child: const Text('افتح'),
                    ),
                  ),
                  ListTile(
                    minTileHeight: SakinaSpacing.minTouch,
                    leading: Icon(
                      Icons.library_music_outlined,
                      color: palette.green,
                    ),
                    title: Text(
                      'اختار ملف أذان من الجهاز',
                      style: SakinaType.body,
                    ),
                    subtitle: Text(
                      values.importError ??
                          'mp3 أو wav أو m4a، والحد الأقصى ٢٠ ميجا',
                      style: SakinaType.caption.copyWith(
                        color: values.importError == null
                            ? palette.muted
                            : palette.green,
                      ),
                    ),
                    trailing: TextButton(
                      onPressed: onImportAdhan,
                      child: const Text('اختار'),
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(SakinaSpacing.md),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: onTestAdhan,
                        icon: const Icon(Icons.play_circle_outline),
                        label: const Text('جرّب إشعار الآن'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (onOpenLibrary != null) ...<Widget>[
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('المحتوى'),
              SakinaCard(
                padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
                child: Column(
                  children: [
                    _row(
                      context,
                      Icons.library_books_outlined,
                      'المكتبة',
                      'حزم الكتب والتفسير: تنزيل، حجم، ومسح',
                      onTap: onOpenLibrary,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: SakinaSpacing.lg),

            // ---- الأذكار ----------------------------------------------
            const SectionTitle('الأذكار'),
            if (values.onOpenTasbih != null ||
                values.adhkarReminders.isNotEmpty)
              SakinaCard(
                padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.xs),
                child: Column(
                  children: [
                    if (values.onOpenTasbih case final openTasbih?)
                      ListTile(
                        minTileHeight: SakinaSpacing.minTouch,
                        leading: Icon(
                          Icons.radio_button_checked,
                          color: palette.green,
                        ),
                        title: Text('المسبحة', style: SakinaType.body),
                        subtitle: Text(
                          'عدّاد تسبيح بعدد محفوظ وهدف ٣٣ أو ١٠٠',
                          style: SakinaType.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_left,
                          color: palette.muted,
                        ),
                        onTap: openTasbih,
                      ),
                    for (final reminder in values.adhkarReminders)
                      SwitchListTile(
                        minTileHeight: SakinaSpacing.minTouch,
                        title: Text(reminder.title, style: SakinaType.body),
                        subtitle: Text(
                          reminder.timeLabel,
                          style: SakinaType.caption.copyWith(
                            color: reminder.on ? palette.green : palette.muted,
                          ),
                        ),
                        value: reminder.on,
                        onChanged: reminder.onToggle,
                        secondary: IconButton(
                          tooltip: 'غيّر الوقت',
                          onPressed: reminder.onTime,
                          icon: Icon(
                            Icons.schedule_outlined,
                            color: reminder.on ? palette.green : palette.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: SakinaSpacing.lg),

            // ---- التطبيق ----------------------------------------------
            const SectionTitle('التطبيق'),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
              child: Column(
                children: [
                  _row(
                    context,
                    Icons.schedule_outlined,
                    'صيغة الوقت',
                    values.use24Hour ? '٢٤ ساعة' : '١٢ ساعة (ص/م)',
                    onTap: onClockToggle,
                  ),
                  _row(
                    context,
                    Icons.pin_outlined,
                    'الأرقام',
                    values.arabicDigits ? 'عربي ٠١٢٣' : 'لاتيني 0123',
                    onTap: onDigitsToggle,
                  ),
                  _row(
                    context,
                    Icons.dark_mode_outlined,
                    'المظهر',
                    values.themeLabel,
                    onTap: _field(SettingsField.theme),
                  ),
                  _row(
                    context,
                    Icons.format_size_outlined,
                    'حجم الخط',
                    values.textSizeLabel,
                    onTap: _field(SettingsField.textSize),
                  ),
                ],
              ),
            ),
            if (values.update case final update?) ...[
              const SizedBox(height: SakinaSpacing.md),
              SakinaCard(
                padding: const EdgeInsets.fromLTRB(
                  SakinaSpacing.md,
                  SakinaSpacing.sm,
                  SakinaSpacing.md,
                  SakinaSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.system_update_outlined,
                          color: palette.green,
                        ),
                        const SizedBox(width: SakinaSpacing.md),
                        Expanded(
                          child: Text(
                            'تحديث التطبيق',
                            style: SakinaType.body.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (update.actionLabel != null)
                          TextButton(
                            onPressed: update.busy ? null : update.onAction,
                            child: Text(update.actionLabel!),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 36),
                      child: Text(
                        update.status,
                        style: SakinaType.caption.copyWith(
                          color: update.busy ? palette.muted : palette.ink,
                        ),
                      ),
                    ),
                    if (update.detail != null)
                      Padding(
                        padding: const EdgeInsets.only(
                          right: 36,
                          top: SakinaSpacing.xs,
                        ),
                        child: Text(
                          update.detail!,
                          style: SakinaType.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ),
                    if (update.progress case final progress?) ...[
                      const SizedBox(height: SakinaSpacing.sm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(SakinaRadius.pill),
                        child: LinearProgressIndicator(value: progress),
                      ),
                    ],
                    if (update.secondaryLabel != null) ...[
                      const SizedBox(height: SakinaSpacing.xs),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          onPressed: update.onSecondary,
                          child: Text(update.secondaryLabel!),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: SakinaSpacing.lg),

            // ---- عن التطبيق -------------------------------------------
            const SectionTitle('عن التطبيق'),
            SakinaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kAppNameAr +
                        ' — تطبيق مجاني بالكامل، بدون إعلانات، وبدون جمع '
                            'بيانات أو إرسالها لخوادم.',
                    style: SakinaType.body,
                  ),
                  const SizedBox(height: SakinaSpacing.sm),
                  Text(
                    'أصوات الأذان:',
                    style: SakinaType.caption.copyWith(color: palette.muted),
                  ),
                  for (final credit in const [
                    'Aaqib Azeez — CC0 (ويكيميديا كومنز)',
                    'Asim Javed — CC0',
                    'Andrewler — CC BY-SA 4.0، مقصوص '
                        '(creativecommons.org/licenses/by-sa/4.0)',
                    'تسجيل ميداني: Fraguando — CC BY-SA 4.0، مقصوص '
                        '(creativecommons.org/licenses/by-sa/4.0)',
                    'تسجيلات أذان: الجمهرة للمحتوى الإسلامي (islamhouse.com)',
                  ])
                    Text(
                      credit,
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                  if (values.tafsirCredits.isNotEmpty) ...[
                    const SizedBox(height: SakinaSpacing.sm),
                    Text(
                      'التفسير:',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                    for (final credit in values.tafsirCredits)
                      Text(
                        credit,
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.md),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
              child: Column(
                children: [
                  _row(
                    context,
                    Icons.volunteer_activism_outlined,
                    'ساعدنا على النشر',
                    'التطبيق مجاني، وتكاليف النشر هي التكلفة الوحيدة',
                    onTap: onOpenSupport,
                  ),
                ],
              ),
            ),
            if (_hasAppInfo) ...[
              const SizedBox(height: SakinaSpacing.md),
              SakinaCard(
                padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
                child: Column(
                  children: [
                    if (onContactDeveloper != null)
                      _row(
                        context,
                        Icons.mail_outline,
                        'تواصل مع المطور',
                        'سؤال، ملاحظة، أو مشكلة في التطبيق',
                        onTap: onContactDeveloper,
                      ),
                    if (onContribute != null)
                      _row(
                        context,
                        Icons.volunteer_activism_outlined,
                        'ساهم في سكينة',
                        'تلاوة، تفسير، أو مراجعة نص',
                        onTap: onContribute,
                      ),
                    if (onOpenPrivacy != null)
                      _row(
                        context,
                        Icons.lock_outline,
                        'سياسة الخصوصية',
                        'إيه اللي بيتحفظ على جهازك وإيه اللي بيطلع',
                        onTap: onOpenPrivacy,
                      ),
                    if (onOpenTerms != null)
                      _row(
                        context,
                        Icons.description_outlined,
                        'شروط الاستخدام',
                        'قواعد استخدام التطبيق والمحتوى',
                        onTap: onOpenTerms,
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: SakinaSpacing.lg),
            BixelCredit(
              onOpenSite: onOpenBixel,
              onOpenFacebook: onOpenFacebook,
            ),
          ],
        ),
      ),
    );
  }

  VoidCallback? _field(SettingsField field) =>
      onFieldTap == null ? null : () => onFieldTap!(field);

  /// Whether «عن التطبيق» has any row to show. A card with no rows in it
  /// is an empty box on the page, so the card itself goes when nothing
  /// under it can be tapped.
  bool get _hasAppInfo =>
      onContactDeveloper != null ||
      onContribute != null ||
      onOpenPrivacy != null ||
      onOpenTerms != null;

  Widget _row(
    BuildContext context,
    IconData icon,
    String title,
    String value, {
    VoidCallback? onTap,
  }) {
    final palette = context.palette;
    return ListTile(
      minTileHeight: SakinaSpacing.minTouch,
      leading: Icon(icon, color: palette.green),
      title: Text(
        title,
        style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        value,
        style: SakinaType.caption.copyWith(color: palette.muted),
      ),
      trailing: onTap == null
          ? const NotReadyBadge()
          : Icon(Icons.chevron_left, color: palette.muted),
      onTap: onTap,
    );
  }
}

/// One option in [SakinaChoiceScreen].
class SakinaChoice {
  const SakinaChoice({
    required this.id,
    required this.label,
    this.note,
    this.group,
  });
  final String id;
  final String label;
  final String? note;

  /// The heading this option sits under, when the list is grouped. A flat
  /// list of twenty recitations is a wall; the mosques are how people look
  /// for one.
  final String? group;
}

/// A plain list of choices that pops with the picked id. Used for the
/// calculation method, madhab, theme, text size and Hijri correction.
class SakinaChoiceScreen extends StatelessWidget {
  const SakinaChoiceScreen({
    super.key,
    required this.title,
    required this.options,
    required this.selectedId,
    required this.onSelect,
    this.footnote,
  });

  final String title;
  final List<SakinaChoice> options;
  final String selectedId;
  final void Function(String id) onSelect;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
            children: [
              for (final option in options)
                ListTile(
                  minTileHeight: SakinaSpacing.minTouch,
                  leading: Icon(
                    option.id == selectedId
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color:
                        option.id == selectedId ? palette.green : palette.muted,
                  ),
                  title: Text(
                    option.label,
                    style: SakinaType.body.copyWith(
                      fontWeight: option.id == selectedId
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                  subtitle: option.note == null
                      ? null
                      : Text(
                          option.note!,
                          style: SakinaType.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                  onTap: () {
                    onSelect(option.id);
                    Navigator.of(context).pop();
                  },
                ),
              if (footnote != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    SakinaSpacing.page,
                    SakinaSpacing.md,
                    SakinaSpacing.page,
                    SakinaSpacing.md,
                  ),
                  child: Text(
                    footnote!,
                    style: SakinaType.caption.copyWith(color: palette.muted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where a user can help the app get published.
///
/// Three things work today: write to the developer, share the app, rate
/// it. The support slot is deliberately empty: taking money for the
/// developer from inside an Android app is a Google Play payments
/// question that has not been decided yet, so nothing here can collect
/// money. The slot says so on screen instead of pretending.
class SakinaSupportScreen extends StatelessWidget {
  const SakinaSupportScreen({
    super.key,
    required this.email,
    this.onContact,
    this.onShare,
    this.supportSlotNote,
  });

  /// The developer's support address, shown as text as well as being
  /// the tap target: a user must be able to read it if the mail app on
  /// their phone is not set up.
  final String email;

  final VoidCallback? onContact;
  final VoidCallback? onShare;

  /// Why the support slot is empty. Defaults to the honest sentence
  /// below; the app may pass its own.
  final String? supportSlotNote;

  static const emptySlotKey = ValueKey<String>('support-slot-empty');

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('ساعدنا على النشر')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              SakinaSpacing.page,
              SakinaSpacing.lg,
              SakinaSpacing.page,
              SakinaSpacing.xl,
            ),
            children: [
              SakinaCard(
                child: Text(
                  kAppNameAr +
                      ' مجاني بالكامل وبدون إعلانات. التكلفة الوحيدة '
                          'عليه هي رسوم النشر على المتاجر، وبنغطيها من غير ما '
                          'نبيع بياناتك ولا نحطّ إعلانات.',
                  style: SakinaType.body,
                ),
              ),
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('تواصل مع المطور'),
              SakinaCard(
                padding: const EdgeInsets.symmetric(
                  vertical: SakinaSpacing.xs,
                ),
                child: Column(
                  children: [
                    ListTile(
                      minTileHeight: SakinaSpacing.minTouch,
                      leading: Icon(Icons.mail_outline, color: palette.green),
                      title: Text(
                        email,
                        style: SakinaType.body.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'لأي مشكلة أو اقتراح',
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_left,
                        color: palette.muted,
                      ),
                      onTap: onContact,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('ساعد التطبيق ينتشر'),
              SakinaCard(
                padding: const EdgeInsets.symmetric(
                  vertical: SakinaSpacing.xs,
                ),
                child: Column(
                  children: [
                    ListTile(
                      minTileHeight: SakinaSpacing.minTouch,
                      leading: Icon(Icons.share_outlined, color: palette.green),
                      title: Text('شارك التطبيق', style: SakinaType.body),
                      subtitle: Text(
                        'ابعت اللينك لحد يستفيد بيه',
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_left,
                        color: palette.muted,
                      ),
                      onTap: onShare,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('دعم تكاليف النشر'),
              Card(
                key: emptySlotKey,
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(SakinaSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'مكان مساهمة',
                              style: SakinaType.section,
                            ),
                          ),
                          const NotReadyBadge(),
                        ],
                      ),
                      const SizedBox(height: SakinaSpacing.sm),
                      Text(
                        supportSlotNote ??
                            'المكان ده فاضي عن قصد. أي طريقة لدعم '
                                'التكاليف لازم تتفق مع سياسة الدفع في '
                                'Google Play الأول، وده لسه تحت القرار.',
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One permission row: what the OS allows, and the button that opens the
/// screen where the user can change it. Null means the answer is still
/// being read, and the row says so rather than showing a wrong state.
Widget _stateRow(
  BuildContext context, {
  required IconData icon,
  required String title,
  required bool? state,
  required String allowedLabel,
  required String deniedLabel,
  required String actionLabel,
  VoidCallback? onAction,
}) {
  final palette = context.palette;
  final ok = state == true;
  final label = state == null ? 'بنفحص…' : (ok ? allowedLabel : deniedLabel);
  return ListTile(
    minTileHeight: SakinaSpacing.minTouch,
    leading: Icon(icon, color: ok ? palette.green : palette.muted),
    title: Text(title, style: SakinaType.body),
    subtitle: Text(
      label,
      style: SakinaType.caption.copyWith(
        color: ok ? palette.green : palette.muted,
      ),
    ),
    trailing: TextButton(onPressed: onAction, child: Text(actionLabel)),
  );
}
