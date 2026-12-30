import 'package:material_ui/material_ui.dart';

import 'app_name.dart';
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
    this.appVersion,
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

  final String? appVersion;
}

/// Settings, one screen, grouped so a user can find a thing without
/// scrolling a wall of rows: place, display, prayer calculation, adhan,
/// then support.
///
/// Every row here changes something the app applies immediately; a row
/// that cannot work yet carries [NotReadyBadge] instead of a chevron.
class SakinaSettingsScreen extends StatelessWidget {
  const SakinaSettingsScreen({
    super.key,
    required this.values,
    this.onFieldTap,
    this.onClockToggle,
    this.onDigitsToggle,
    this.onAdhanToggle,
    this.onOpenSupport,
  });

  final SettingsValues values;
  final void Function(SettingsField field)? onFieldTap;
  final VoidCallback? onClockToggle;
  final VoidCallback? onDigitsToggle;
  final void Function(String prayerId, bool on)? onAdhanToggle;
  final VoidCallback? onOpenSupport;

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
            const SizedBox(height: SakinaSpacing.lg),
            const SectionTitle('الموقع'),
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
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.lg),
            const SectionTitle('العرض'),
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
            const SizedBox(height: SakinaSpacing.lg),
            const SectionTitle('الصلاة'),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
              child: Column(
                children: [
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
            const SizedBox(height: SakinaSpacing.lg),
            const SectionTitle('تنبيه الأذان'),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.xs),
              child: values.adhanToggles.isEmpty
                  ? ListTile(
                      minTileHeight: SakinaSpacing.minTouch,
                      leading: Icon(
                        Icons.notifications_outlined,
                        color: palette.green,
                      ),
                      title: Text('تنبيه الأذان', style: SakinaType.body),
                      subtitle: Text(
                        'بيتظبط في قسم الأذان، وهو اللي بيوصل التنبيه '
                        'على الموبايل.',
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      trailing: const NotReadyBadge(),
                    )
                  : Column(
                      children: [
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
            const SizedBox(height: SakinaSpacing.lg),
            const SectionTitle('الدعم'),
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
            const SizedBox(height: SakinaSpacing.md),
            SakinaCard(
              child: Text(
                'تطبيق مجاني بالكامل، بدون إعلانات، وبدون جمع بيانات '
                'أو إرسالها لخوادم.',
                style: SakinaType.body,
              ),
            ),
          ],
        ),
      ),
    );
  }

  VoidCallback? _field(SettingsField field) =>
      onFieldTap == null ? null : () => onFieldTap!(field);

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
  const SakinaChoice({required this.id, required this.label, this.note});
  final String id;
  final String label;
  final String? note;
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
    this.onRate,
    this.supportSlotNote,
  });

  /// The developer's support address, shown as text as well as being
  /// the tap target: a user must be able to read it if the mail app on
  /// their phone is not set up.
  final String email;

  final VoidCallback? onContact;
  final VoidCallback? onShare;
  final VoidCallback? onRate;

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
                    const Divider(height: 1),
                    ListTile(
                      minTileHeight: SakinaSpacing.minTouch,
                      leading: Icon(
                        Icons.star_outline,
                        color: palette.green,
                      ),
                      title: Text('قيّم التطبيق', style: SakinaType.body),
                      subtitle: Text(
                        'التقييم بيساعد غيره يلاقيه',
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_left,
                        color: palette.muted,
                      ),
                      onTap: onRate,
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
