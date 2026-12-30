import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'hadith.dart';
import 'palette.dart';
import 'verification.dart';

/// The verification state, always visible, never implied by a grade.
///
/// A record marked [VerificationStatus.verified] without a date never gets
/// here: the model withholds it. So this badge can only say "verified" for a
/// record a human actually checked, and says the date.
class VerificationBadge extends StatelessWidget {
  const VerificationBadge({super.key, required this.hadith});

  final Hadith hadith;

  ({Color background, Color border, Color text, String label}) _styleFor(
    SakinaPalette palette,
  ) => switch (hadith.verificationStatus) {
    VerificationStatus.verified => (
      background: palette.mint,
      border: palette.green,
      text: palette.deepGreen,
      label: hadith.lastVerifiedAt == null
          ? 'مُتحقَّق منه'
          : 'مُتحقَّق منه · ${formatDate(hadith.lastVerifiedAt!)}',
    ),
    VerificationStatus.needsReview => (
      background: palette.gold.withValues(alpha: 0.18),
      border: palette.gold,
      text: const Color(0xFF7A5E00),
      label: 'قيد المراجعة',
    ),
    VerificationStatus.sourceUnavailable => (
      background: palette.line.withValues(alpha: 0.6),
      border: palette.muted,
      text: palette.muted,
      label: 'المصدر غير متاح',
    ),
    VerificationStatus.notVerified => (
      background: palette.danger.withValues(alpha: 0.10),
      border: palette.danger,
      text: palette.danger,
      label: 'غير متحقَّق منه',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(paletteOf(context));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(SakinaRadius.pill),
        border: Border.all(color: style.border),
      ),
      child: Text(
        style.label,
        style: SakinaType.caption.copyWith(
          color: style.text,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Every ruling on the record, each with the scholar who gave it.
class RulingsBlock extends StatelessWidget {
  const RulingsBlock({super.key, required this.hadith, this.compact = false});

  final Hadith hadith;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final rulings = hadith.rulings;
    if (rulings.isEmpty) {
      // No grade in the source is not "authentic by default": say so.
      return Text(
        'المصدر مش ذاكر حكمًا لهذا الحديث؛ مش بنضيف حكمًا من عندنا.',
        style: SakinaType.caption.copyWith(color: paletteOf(context).muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rulings.length; i++) ...[
          if (i > 0) const SizedBox(height: SakinaSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Icon(
                  Icons.gavel_outlined,
                  size: 15,
                  color: paletteOf(context).green,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: rulings[i].grade,
                        style: SakinaType.body.copyWith(
                          fontWeight: FontWeight.w800,
                          color: paletteOf(context).ink,
                        ),
                      ),
                      TextSpan(
                        text: ' — ${rulings[i].scholarName}',
                        style: SakinaType.body.copyWith(
                          color: paletteOf(context).muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
        if (rulings.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: SakinaSpacing.xs),
            child: Text(
              'أحكام مختلفة، كل واحد منسوب لصاحبه — مش بنخلط بينها.',
              style: SakinaType.caption.copyWith(
                color: paletteOf(context).muted,
              ),
            ),
          ),
      ],
    );
  }
}

/// The takhrij exactly as the source gives it, or nothing.
class TakhrijBlock extends StatelessWidget {
  const TakhrijBlock({super.key, required this.hadith});

  final Hadith hadith;

  @override
  Widget build(BuildContext context) {
    final takhrij = hadith.takhrij;
    if (takhrij == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('التخريج'),
        Text(takhrij, style: SakinaType.body),
      ],
    );
  }
}

/// The original source: its name and its link, always shown together.
class SourceLinkRow extends StatelessWidget {
  const SourceLinkRow({super.key, required this.hadith, this.onOpenSource});

  final Hadith hadith;

  /// Opens the source in a browser. Null when the build has no way to open
  /// a link; the URL is still shown so it can be read or copied.
  final void Function(String url)? onOpenSource;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'المصدر: ${hadith.sourceName}',
        style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: SakinaSpacing.xs),
      SelectableText(
        hadith.sourceUrl,
        style: SakinaType.caption.copyWith(color: paletteOf(context).green),
      ),
      if (onOpenSource != null)
        Padding(
          padding: const EdgeInsets.only(top: SakinaSpacing.xs),
          child: TextButton.icon(
            onPressed: () => onOpenSource!(hadith.sourceUrl),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('فتح المصدر الأصلي'),
            style: TextButton.styleFrom(
              foregroundColor: paletteOf(context).deepGreen,
              minimumSize: const Size(SakinaSpacing.minTouch, 36),
            ),
          ),
        ),
    ],
  );
}

/// A hadith in a list: the text, where it sits, its rulings, and the
/// badges that say how far it has been checked.
class HadithCard extends StatelessWidget {
  const HadithCard({
    super.key,
    required this.hadith,
    this.onTap,
    this.trailing,
  });

  final Hadith hadith;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final place = [
      hadith.bookName,
      if (hadith.chapterName != null) hadith.chapterName!,
      if (hadith.hadithNumber != null) 'رقم ${hadith.hadithNumber}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: SakinaSpacing.sm),
      child: SakinaCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(SakinaRadius.md),
          child: Padding(
            padding: const EdgeInsets.all(SakinaSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        place,
                        style: SakinaType.caption.copyWith(
                          color: paletteOf(context).muted,
                        ),
                      ),
                    ),
                    VerificationBadge(hadith: hadith),
                  ],
                ),
                const SizedBox(height: SakinaSpacing.sm),
                Text(
                  hadith.arabicText,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: SakinaType.body.copyWith(height: 1.7),
                ),
                if (hadith.narrator != null)
                  Padding(
                    padding: const EdgeInsets.only(top: SakinaSpacing.xs),
                    child: Text(
                      'الراوي: ${hadith.narrator}',
                      style: SakinaType.caption.copyWith(
                        color: paletteOf(context).muted,
                      ),
                    ),
                  ),
                const SizedBox(height: SakinaSpacing.sm),
                RulingsBlock(hadith: hadith, compact: true),
                if (hadith.isTruncated)
                  Padding(
                    padding: const EdgeInsets.only(top: SakinaSpacing.xs),
                    child: Text(
                      'النص مختصر: ${hadith.truncationNote}',
                      style: SakinaType.caption.copyWith(
                        color: paletteOf(context).danger,
                      ),
                    ),
                  ),
                if (trailing != null)
                  Padding(
                    padding: const EdgeInsets.only(top: SakinaSpacing.xs),
                    child: trailing,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ISO date in Latin digits: a verification date is a record, not a display
/// preference, so it is not reformatted by the clock settings.
String formatDate(DateTime value) {
  final utc = value.toUtc();
  final month = utc.month.toString().padLeft(2, '0');
  final day = utc.day.toString().padLeft(2, '0');
  return '${utc.year}-$month-$day';
}
