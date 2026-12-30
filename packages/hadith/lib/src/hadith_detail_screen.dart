import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'hadith.dart';
import 'palette.dart';
import 'widgets.dart';

/// One hadith, shown whole: the text as the source has it, who narrated it,
/// where it sits, every ruling with its scholar, the takhrij, the
/// verification state, and the link back to the source.
class HadithDetailScreen extends StatelessWidget {
  const HadithDetailScreen({
    super.key,
    required this.hadith,
    this.onOpenSource,
    this.onShare,
    this.onToggleSave,
    this.saved = false,
  });

  final Hadith hadith;
  final void Function(String url)? onOpenSource;
  final void Function(Hadith hadith)? onShare;
  final void Function(Hadith hadith)? onToggleSave;
  final bool saved;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('الحديث'),
        actions: [
          if (onToggleSave != null)
            IconButton(
              onPressed: () => onToggleSave!(hadith),
              tooltip: saved ? 'شيل من المحفوظة' : 'حفظ الحديث',
              icon: Icon(
                saved ? Icons.bookmark : Icons.bookmark_border,
                color: saved
                    ? paletteOf(context).gold
                    : paletteOf(context).deepGreen,
              ),
            ),
          if (onShare != null)
            IconButton(
              onPressed: () => onShare!(hadith),
              tooltip: 'مشاركة الحديث',
              icon: const Icon(Icons.share_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            SakinaSpacing.page,
            SakinaSpacing.md,
            SakinaSpacing.page,
            SakinaSpacing.xl,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      hadith.bookName,
                      if (hadith.hadithNumber != null)
                        'رقم ${hadith.hadithNumber}',
                    ].join(' · '),
                    style: SakinaType.caption.copyWith(
                      color: paletteOf(context).muted,
                    ),
                  ),
                ),
                VerificationBadge(hadith: hadith),
              ],
            ),
            const SizedBox(height: SakinaSpacing.md),
            SakinaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hadith.arabicText,
                    style: SakinaType.body.copyWith(fontSize: 18, height: 2.0),
                  ),
                  if (hadith.isTruncated)
                    Padding(
                      padding: const EdgeInsets.only(top: SakinaSpacing.sm),
                      child: Text(
                        'النص مختصر — ${hadith.truncationNote}',
                        style: SakinaType.caption.copyWith(
                          color: paletteOf(context).danger,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.md),
            SakinaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hadith.narrator != null) ...[
                    _row(context, 'الراوي', hadith.narrator!),
                    const SizedBox(height: SakinaSpacing.sm),
                  ],
                  _row(context, 'الكتاب', hadith.bookName),
                  if (hadith.chapterName != null) ...[
                    const SizedBox(height: SakinaSpacing.sm),
                    _row(context, 'الباب', hadith.chapterName!),
                  ],
                  if (hadith.hadithNumber != null) ...[
                    const SizedBox(height: SakinaSpacing.sm),
                    _row(context, 'رقم الحديث', hadith.hadithNumber!),
                  ],
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.md),
            const SectionTitle('الحكم'),
            SakinaCard(child: RulingsBlock(hadith: hadith)),
            if (hadith.takhrij != null) ...[
              const SizedBox(height: SakinaSpacing.md),
              TakhrijBlock(hadith: hadith),
            ],
            const SizedBox(height: SakinaSpacing.md),
            SakinaCard(
              child: SourceLinkRow(hadith: hadith, onOpenSource: onOpenSource),
            ),
            const SizedBox(height: SakinaSpacing.md),
            Text(
              'النص منقول كما هو من المصدر بدون تعديل. '
              'حالة التحقق: ${hadith.verificationStatus.labelAr}.',
              style: SakinaType.caption.copyWith(
                color: paletteOf(context).muted,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _row(BuildContext context, String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 84,
        child: Text(
          label,
          style: SakinaType.caption.copyWith(color: paletteOf(context).muted),
        ),
      ),
      Expanded(
        child: Text(
          value,
          style: SakinaType.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}
