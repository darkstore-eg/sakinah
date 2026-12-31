/// The heart section: مرآة القلب and بوصلة الخير on one calm screen.
///
/// The screen asks, it never grades. There is no percentage, no streak, no
/// badge and no comparison with anyone: what the person answered is shown
/// back to them, and a question they leave alone stays unanswered. The two
/// records live on the device, so the footer says so plainly.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'compass.dart';
import 'day.dart';
import 'mirror.dart';

/// The line the section opens with: what this place is, and what it is
/// not. Shown once, above both cards.
const kHeartIntroAr =
    'مساحة هادية ليك لوحدك. تسأل نفسك سؤال أو اتنين، وتلاقي عمل صغير '
    'تعمله النهاردة. مفيش درجات ولا مقارنة، ومفيش حد بيشوف حاجة. '
    'اللي مش عايز تجاوبه سيبه فاضي.';

/// The line under the deed card: one deed a day, chosen by the date, and
/// nothing more than a reminder.
const kDeedLineAr =
    'عمل واحد كل يوم، بيتغيّر مع التاريخ. مش فريضة ولا فتوى، مجرد تذكير.';

/// The daily heart screen: today's check-in, today's good deed, and a
/// short log of the days before.
class HeartDailyScreen extends StatefulWidget {
  const HeartDailyScreen({
    super.key,
    required this.mirrorStore,
    required this.compassStore,
    this.arabicDigits = true,
  });

  final MirrorStore mirrorStore;
  final CompassStore compassStore;

  /// Arabic-Indic digits in the dates, matching the rest of the app.
  final bool arabicDigits;

  @override
  State<HeartDailyScreen> createState() => _HeartDailyScreenState();
}

class _HeartDailyScreenState extends State<HeartDailyScreen> {
  /// Today's answers. Null until the record has been read, so the screen
  /// never shows an empty day and then fills it in.
  MirrorEntry? _today;

  List<MirrorEntry> _pastDays = const <MirrorEntry>[];
  List<DoneDeed> _pastDeeds = const <DoneDeed>[];
  bool _doneToday = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    MirrorEntry today;
    List<MirrorEntry> pastDays;
    bool doneToday;
    List<DoneDeed> pastDeeds;
    try {
      today = await widget.mirrorStore.loadToday();
      pastDays = await widget.mirrorStore.history();
      doneToday = await widget.compassStore.isDoneToday();
      pastDeeds = await widget.compassStore.history();
    } on Object {
      // A storage that cannot answer must not leave the screen blank: it
      // opens on an empty day and taps still work for this visit.
      if (!mounted) return;
      setState(() => _today ??= MirrorEntry(day: widget.mirrorStore.today));
      return;
    }
    if (!mounted) return;
    setState(() {
      _today = today;
      _pastDays = pastDays;
      _pastDeeds = pastDeeds;
      _doneToday = doneToday;
    });
  }

  /// Sets one answer. Tapping the answer that is already chosen clears it,
  /// so every question can go back to unanswered: the screen asks, and
  /// leaving a question alone is always possible.
  Future<void> _answer(MirrorQuestion question, bool value) async {
    final current = _today ?? MirrorEntry(day: widget.mirrorStore.today);
    final next = current.answerFor(question) == value ? null : value;
    await _write(
      () => widget.mirrorStore.answer(question, next),
      () => current.withAnswer(question, next),
    );
  }

  Future<void> _improve(String id) async {
    final current = _today ?? MirrorEntry(day: widget.mirrorStore.today);
    final next = current.improve == id ? null : id;
    await _write(
      () => widget.mirrorStore.setImprove(next),
      () => current.withImprove(next),
    );
  }

  /// Writes an answer and shows it. A failed write keeps the answer on
  /// screen: the tap the person just made is not thrown away, and the next
  /// tap tries the store again.
  Future<void> _write(
    Future<MirrorEntry> Function() save,
    MirrorEntry Function() shown,
  ) async {
    MirrorEntry entry;
    try {
      entry = await save();
    } on Object {
      entry = shown();
    }
    if (!mounted) return;
    setState(() => _today = entry);
  }

  Future<void> _markDone() async {
    if (_doneToday) return;
    setState(() => _doneToday = true);
    try {
      await widget.compassStore.markDone(widget.compassStore.todayDeed);
    } on Object {
      // The mark stays on screen; a later tap writes it again.
    }
  }

  Future<void> _undo() async {
    if (!_doneToday) return;
    setState(() => _doneToday = false);
    try {
      await widget.compassStore.undoToday();
    } on Object {
      // Same: the screen already shows it taken back.
    }
  }

  /// The days before today, newest first, with the mirror's answers and the
  /// deed done on each. A day with nothing recorded is not listed at all.
  List<_LogDay> get _log {
    final byDay = <String, _LogDay>{};
    for (final entry in _pastDays) {
      (byDay[entry.day] ??= _LogDay(entry.day)).mirror = entry;
    }
    for (final done in _pastDeeds) {
      (byDay[done.day] ??= _LogDay(done.day)).deed = done.deed;
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return <_LogDay>[for (final day in days.take(14)) byDay[day]!];
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final today = _today;
    final now = widget.mirrorStore.clock();
    final deed = widget.compassStore.todayDeed;
    final log = _log;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: SakinaSpacing.page,
            vertical: SakinaSpacing.lg,
          ),
          children: [
            const Text('القلب', style: SakinaType.title),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              dayLabelAr(
                now,
                arabicDigits: widget.arabicDigits,
                withYear: true,
              ),
              style: SakinaType.body.copyWith(color: palette.muted),
            ),
            const SizedBox(height: SakinaSpacing.lg),
            if (today == null)
              const Padding(
                padding: EdgeInsets.all(SakinaSpacing.lg),
                child: Center(child: Text('…', style: SakinaType.body)),
              )
            else ...[
              Text(
                kHeartIntroAr,
                style: SakinaType.body.copyWith(color: palette.muted),
              ),
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('مرآة القلب'),
              SakinaCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final question in MirrorQuestion.values) ...[
                      const SizedBox(height: SakinaSpacing.md),
                      Text(
                        question.questionAr,
                        style: SakinaType.body.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: SakinaSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: _AnswerChoice(
                              label: 'أيوه',
                              selected: today.answerFor(question) == true,
                              onTap: () => _answer(question, true),
                            ),
                          ),
                          const SizedBox(width: SakinaSpacing.sm),
                          Expanded(
                            child: _AnswerChoice(
                              label: 'مش النهاردة',
                              selected: today.answerFor(question) == false,
                              onTap: () => _answer(question, false),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: SakinaSpacing.lg),
                    const Text(
                      'العبادة اللي عايز تحسنها بكرة',
                      style: SakinaType.section,
                    ),
                    const SizedBox(height: SakinaSpacing.xs),
                    Text(
                      'اختار واحدة، ولو مش عايز تختار سيبها.',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                    Wrap(
                      spacing: SakinaSpacing.sm,
                      runSpacing: SakinaSpacing.sm,
                      children: [
                        for (final option in kImproveOptions)
                          _ChoiceChip(
                            label: option.labelAr,
                            selected: today.improve == option.id,
                            onTap: () => _improve(option.id),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('بوصلة الخير'),
              SakinaCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'عمل خير واحد النهاردة',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                    const SizedBox(height: SakinaSpacing.xs),
                    Text(deed.titleAr, style: SakinaType.title),
                    const SizedBox(height: SakinaSpacing.xs),
                    Text(deed.noteAr, style: SakinaType.body),
                    const SizedBox(height: SakinaSpacing.md),
                    if (_doneToday)
                      Row(
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: palette.green,
                            size: 20,
                          ),
                          const SizedBox(width: SakinaSpacing.sm),
                          Text(
                            'تسجّل',
                            style: SakinaType.body.copyWith(
                              color: palette.green,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _undo,
                            child: const Text('تراجع'),
                          ),
                        ],
                      )
                    else
                      _PrimaryButton(label: 'عملته', onTap: _markDone),
                    const SizedBox(height: SakinaSpacing.sm),
                    Text(
                      kDeedLineAr,
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('السجل'),
              if (log.isEmpty)
                SakinaCard(
                  child: Text(
                    'لسه مفيش أيام مسجّلة. أول ما تسجّل حاجة هتلاقيها هنا.',
                    style: SakinaType.body.copyWith(color: palette.muted),
                  ),
                )
              else ...[
                SakinaCard(
                  padding: const EdgeInsets.symmetric(
                    vertical: SakinaSpacing.sm,
                  ),
                  child: Column(
                    children: [
                      for (final day in log)
                        _LogRow(
                          row: day,
                          arabicDigits: widget.arabicDigits,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: SakinaSpacing.xs),
                Text(
                  'الأخضر يعني أيوه، والرمادي يعني مش النهاردة.',
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
              ],
              const SizedBox(height: SakinaSpacing.xl),
              Text(
                'كل حاجة هنا محفوظة على جهازك وبس. '
                'مفيش إرسال، ومفيش حساب، ومحدش بيشوفها غيرك.',
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One yes/no answer. The chosen one is filled; the other stays quiet.
class _AnswerChoice extends StatelessWidget {
  const _AnswerChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SakinaRadius.md),
      child: Container(
        constraints: const BoxConstraints(minHeight: SakinaSpacing.minTouch),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? palette.deepGreen : palette.card,
          borderRadius: BorderRadius.circular(SakinaRadius.md),
          border:
              Border.all(color: selected ? palette.deepGreen : palette.line),
        ),
        child: Text(
          label,
          style: SakinaType.body.copyWith(
            color: selected ? palette.onDeepGreen : palette.ink,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// One choice for tomorrow's improvement: a quiet pill, filled when chosen.
class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SakinaRadius.pill),
      child: Container(
        constraints: const BoxConstraints(minHeight: SakinaSpacing.minTouch),
        padding: const EdgeInsets.symmetric(horizontal: SakinaSpacing.md),
        // No alignment: the pill hugs its label, so the wrap reads as a row
        // of choices rather than a column of full-width buttons.
        decoration: BoxDecoration(
          color: selected ? palette.mintSurface : palette.card,
          borderRadius: BorderRadius.circular(SakinaRadius.pill),
          border: Border.all(color: selected ? palette.green : palette.line),
        ),
        child: Text(
          label,
          style: SakinaType.body.copyWith(
            color: selected ? palette.green : palette.ink,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// The one action on the deed card.
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SakinaRadius.md),
      child: Container(
        constraints: const BoxConstraints(minHeight: SakinaSpacing.minTouch),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.deepGreen,
          borderRadius: BorderRadius.circular(SakinaRadius.md),
        ),
        child: Text(
          label,
          style: SakinaType.body.copyWith(
            color: palette.onDeepGreen,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// One day in the log: the date, the deed if one was recorded, and the
/// answers that were given.
final class _LogDay {
  _LogDay(this.day);

  final String day;
  MirrorEntry? mirror;
  GoodDeed? deed;
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.row, required this.arabicDigits});

  final _LogDay row;
  final bool arabicDigits;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final date = parseDayKey(row.day);
    final deed = row.deed;
    final answers = <Widget>[
      for (final question in MirrorQuestion.values)
        if (row.mirror?.answerFor(question) case final answer?)
          _Tag(label: question.shortAr, yes: answer),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SakinaSpacing.md,
        vertical: SakinaSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  date == null
                      ? row.day
                      : dayLabelAr(date, arabicDigits: arabicDigits),
                  style: SakinaType.caption.copyWith(
                    color: palette.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (deed != null)
                Text(
                  '✓ ${deed.titleAr}',
                  style: SakinaType.caption.copyWith(color: palette.green),
                ),
            ],
          ),
          if (answers.isNotEmpty) ...[
            const SizedBox(height: SakinaSpacing.xs),
            Wrap(
              spacing: SakinaSpacing.xs,
              runSpacing: SakinaSpacing.xs,
              children: answers,
            ),
          ],
        ],
      ),
    );
  }
}

/// One answer in the log. Filled for a yes, quiet for a "not today": the
/// same two colours the screen uses, with no red and no count.
class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.yes});

  final String label;
  final bool yes;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: yes ? palette.mintSurface : Colors.transparent,
        borderRadius: BorderRadius.circular(SakinaRadius.pill),
        border: Border.all(color: yes ? palette.green : palette.line),
      ),
      child: Text(
        label,
        style: SakinaType.caption.copyWith(
          color: yes ? palette.green : palette.muted,
          fontWeight: yes ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}
