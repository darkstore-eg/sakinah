/// The fasting section: what today is, the days coming, and the reminder.
///
/// The screen reports; it does not rule. Every line about a day says which
/// calendar rule put it there (Ramadan, a Monday or a Thursday, the white
/// days), and a day the Law forbids fasting says so instead of being
/// counted as a voluntary fast.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'day.dart';
import 'preferences.dart';
import 'store.dart';

/// The line under the title: what this section does and does not do.
const String kFastingIntroAr =
    'التواريخ الهجرية محسوبة على الجهاز من تقويم أم القرى، بنفس تعديل '
    'الإعدادات. الشاشة بتعرض الأيام اللي الصيام فيها سنة أو فرض، '
    'ومش بتفتي في حالة حد بعينه.';

/// The line at the bottom of the reminder card.
const String kFastingReminderNoteAr =
    'إشعار محلي على جهازك، مش من سيرفر. بيتجدّد كل مرة تفتح التطبيق، '
    'وبيفضل شغال لو النت مقفول.';

/// What the person marked for today, with no judgement attached.
const String kFastingMarkNoteAr =
    'التسجيل ده ليك وحدك، على جهازك، ومحدش بيشوفه.';

class FastingScreen extends StatefulWidget {
  const FastingScreen({
    super.key,
    required this.store,
    required this.now,
    this.arabicDigits = true,
    this.hijriAdjustmentDays = 0,
    this.onPreferencesChanged,
  });

  final FastingPreferencesStore store;

  /// The clock. Injected so a capture or a test does not move with the hour.
  final DateTime Function() now;

  final bool arabicDigits;

  /// The ±1 day correction the settings screen holds for the Hijri date.
  final int hijriAdjustmentDays;

  /// Called after every change. The app uses it to rebuild the notification
  /// schedule; a build without notifications leaves it null and the screen
  /// still works.
  final Future<void> Function(FastingPreferences preferences)?
      onPreferencesChanged;

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  FastingPreferences? _preferences;
  FastingDay? _today;
  List<FastingDay> _upcoming = const <FastingDay>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    FastingPreferences preferences;
    try {
      preferences = await widget.store.load();
    } on Object {
      // A storage that cannot answer must not leave the screen blank: it
      // opens on the defaults and a tap still works for this visit.
      preferences = const FastingPreferences();
    }
    if (!mounted) return;
    final now = widget.now();
    setState(() {
      _preferences = preferences;
      _today = fastingDayFor(
        now,
        hijriAdjustmentDays: widget.hijriAdjustmentDays,
      );
      _upcoming = upcomingFastingDays(
        from: now,
        hijriAdjustmentDays: widget.hijriAdjustmentDays,
      );
    });
  }

  Future<void> _write(FastingPreferences next) async {
    setState(() => _preferences = next);
    try {
      await widget.store.save(next);
    } on Object {
      // The choice stays on screen: the tap the person just made is not
      // thrown away, and the next tap writes again.
    }
    await widget.onPreferencesChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final preferences = _preferences;
    return Scaffold(
      appBar: AppBar(title: const Text('الصيام')),
      body: preferences == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                SakinaSpacing.page,
                SakinaSpacing.md,
                SakinaSpacing.page,
                SakinaSpacing.xl,
              ),
              children: <Widget>[
                Text(
                  kFastingIntroAr,
                  style: SakinaType.body.copyWith(color: palette.muted),
                ),
                const SizedBox(height: SakinaSpacing.lg),
                _TodayCard(
                  today: _today,
                  arabicDigits: widget.arabicDigits,
                ),
                const SizedBox(height: SakinaSpacing.lg),
                const SectionTitle('تسجيل النهاردة'),
                SakinaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: SakinaSpacing.sm,
                        runSpacing: SakinaSpacing.sm,
                        children: <Widget>[
                          for (final mark in FastingMark.values)
                            _Choice(
                              label: mark.labelAr,
                              selected: _today == null
                                  ? mark == FastingMark.none
                                  : preferences.markFor(_today!.date) == mark,
                              onTap: _today == null
                                  ? null
                                  : () => _markToday(mark),
                            ),
                        ],
                      ),
                      const SizedBox(height: SakinaSpacing.sm),
                      Text(
                        kFastingMarkNoteAr,
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: SakinaSpacing.lg),
                const SectionTitle('الأيام الجاية'),
                if (_upcoming.isEmpty)
                  SakinaCard(
                    child: Text(
                      'مفيش أيام صيام في الفترة الجاية.',
                      style: SakinaType.body.copyWith(color: palette.muted),
                    ),
                  )
                else
                  SakinaCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: SakinaSpacing.sm,
                    ),
                    child: Column(
                      children: <Widget>[
                        for (final day in _upcoming)
                          _UpcomingRow(
                            day: day,
                            arabicDigits: widget.arabicDigits,
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: SakinaSpacing.lg),
                const SectionTitle('التذكير'),
                SakinaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'تذكير ليلة الصيام',
                                  style: SakinaType.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: SakinaSpacing.xs),
                                Text(
                                  'إشعار قبل يوم الصيام بيوم',
                                  style: SakinaType.caption.copyWith(
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: preferences.reminderEnabled,
                            onChanged: (on) => _write(
                              preferences.withReminder(on),
                            ),
                          ),
                        ],
                      ),
                      if (preferences.reminderEnabled) ...<Widget>[
                        const SizedBox(height: SakinaSpacing.md),
                        Text(
                          'الساعة',
                          style: SakinaType.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                        const SizedBox(height: SakinaSpacing.xs),
                        Wrap(
                          spacing: SakinaSpacing.sm,
                          runSpacing: SakinaSpacing.sm,
                          children: <Widget>[
                            for (final minutes in kFastingReminderChoices)
                              _Choice(
                                label: fastingReminderHourLabel(
                                  minutes,
                                  arabicDigits: widget.arabicDigits,
                                ),
                                selected:
                                    preferences.reminderMinutes == minutes,
                                onTap: () => _write(
                                  preferences.withReminderMinutes(minutes),
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: SakinaSpacing.sm),
                      Text(
                        kFastingReminderNoteAr,
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: SakinaSpacing.lg),
                Text(
                  'قضاء الفوائت ما بيدخلش هنا: الشاشة بتسجّل اللي بتختاره '
                  'النهاردة، والحكم في حالتك تسأل فيه عالم.',
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
              ],
            ),
    );
  }

  Future<void> _markToday(FastingMark mark) async {
    final preferences = _preferences;
    final today = _today;
    if (preferences == null || today == null) return;
    final current = preferences.markFor(today.date);
    // Tapping the chosen mark again clears it, so a day can go back to
    // unwritten.
    final next = current == mark ? FastingMark.none : mark;
    await _write(preferences.withMark(today.date, next));
  }
}

/// Today, in the one strong card on the screen.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.today, required this.arabicDigits});

  final FastingDay? today;
  final bool arabicDigits;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final day = today;
    final String headline;
    final String detail;
    if (day == null) {
      headline = 'التاريخ خارج مدى التقويم';
      detail = 'التقويم الهجري في التطبيق يغطي ١٤٤٠–١٤٧٠ هـ.';
    } else if (day.isForbidden) {
      headline = 'مش يوم صيام';
      detail = day.forbiddenReasonAr ?? '';
    } else if (day.isFasting) {
      headline = day.labelsAr;
      detail = '${day.rulingAr} — ${day.dayLabel(arabicDigits: arabicDigits)}';
    } else {
      headline = 'مش من أيام الصيام';
      detail = day.dayLabel(arabicDigits: arabicDigits);
    }
    return Container(
      padding: const EdgeInsets.all(SakinaSpacing.lg),
      decoration: BoxDecoration(
        color: palette.deepGreen,
        borderRadius: BorderRadius.circular(SakinaRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'صيام النهاردة',
            style: SakinaType.caption.copyWith(color: palette.mint),
          ),
          const SizedBox(height: SakinaSpacing.sm),
          Text(
            headline,
            style: SakinaType.title.copyWith(color: palette.onDeepGreen),
          ),
          const SizedBox(height: SakinaSpacing.xs),
          Text(detail, style: SakinaType.body.copyWith(color: palette.mint)),
        ],
      ),
    );
  }
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.day, required this.arabicDigits});

  final FastingDay day;
  final bool arabicDigits;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SakinaSpacing.md,
        vertical: SakinaSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          Icon(
            day.kinds.contains(FastingKind.ramadan)
                ? Icons.nightlight_round
                : Icons.brightness_2_outlined,
            color: day.kinds.contains(FastingKind.ramadan)
                ? palette.gold
                : palette.green,
            size: 20,
          ),
          const SizedBox(width: SakinaSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  day.labelsAr,
                  style: SakinaType.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  day.dayLabel(arabicDigits: arabicDigits),
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
          Text(
            day.rulingAr,
            style: SakinaType.caption.copyWith(
              color: day.rulingAr == 'فرض' ? palette.gold : palette.green,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the three answers on this screen. A rounded outline that fills
/// when chosen, the same shape the heart section uses.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? palette.mintSurface : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SakinaRadius.pill),
        side: BorderSide(color: selected ? palette.green : palette.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SakinaRadius.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(
            horizontal: SakinaSpacing.md,
            vertical: SakinaSpacing.sm,
          ),
          child: Text(
            label,
            style: SakinaType.body.copyWith(
              color: selected ? palette.green : palette.ink,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
