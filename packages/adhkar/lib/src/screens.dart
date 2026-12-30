/// The adhkar section: categories, the dhikr text with its reference, and
/// an offline counter that remembers today's progress.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'model.dart';
import 'progress.dart';
import 'repository.dart';

/// The review line the section carries.
///
/// The owner reported that the texts were reviewed and passed review. No
/// reviewer name and no institution were supplied, so neither is shown: the
/// line says what is known and nothing more.
const adhkarReviewLineAr =
    'مراجعة شرعية: النصوص راجعها مراجع شرعي وطلعت صحيحة.';

/// Arabic-Indic digits by default, matching the rest of the app's setting.
String _number(int value, bool arabicDigits) {
  final latin = value.toString();
  if (!arabicDigits) return latin;
  const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return latin.split('').map((d) => arabic[int.parse(d)]).join();
}

/// Categories of the book, each with how much of it is done today.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({
    super.key,
    required this.repository,
    required this.progressStore,
    this.arabicDigits = true,
  });

  final AdhkarRepository repository;
  final AdhkarProgressStore progressStore;
  final bool arabicDigits;

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  late Future<AdhkarCorpus> _corpus;
  AdhkarProgress? _progress;

  @override
  void initState() {
    super.initState();
    _corpus = widget.repository.load();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final progress = await widget.progressStore.load();
    if (!mounted) return;
    setState(() => _progress = progress);
  }

  Future<void> _openCategory(AdhkarCategory category) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdhkarCategoryScreen(
          category: category,
          progressStore: widget.progressStore,
          arabicDigits: widget.arabicDigits,
        ),
      ),
    );
    await _loadProgress();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: FutureBuilder<AdhkarCorpus>(
          future: _corpus,
          builder: (context, snapshot) {
            final corpus = snapshot.data;
            return ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: SakinaSpacing.page,
                vertical: SakinaSpacing.lg,
              ),
              children: [
                const Text('الأذكار', style: SakinaType.title),
                const SizedBox(height: SakinaSpacing.md),
                if (corpus != null) _SourceCard(source: corpus.source),
                const SizedBox(height: SakinaSpacing.lg),
                if (snapshot.hasError)
                  const SakinaCard(
                    child: Text(
                      'تعذّر تحميل نصوص الأذكار من التطبيق. '
                      'مش بنعرض نص بديل عشان ما يبقاش فيه نص غلط.',
                      style: SakinaType.body,
                    ),
                  )
                else if (corpus == null)
                  const Padding(
                    padding: EdgeInsets.all(SakinaSpacing.lg),
                    child: Center(child: Text('…', style: SakinaType.body)),
                  )
                else ...[
                  const SectionTitle('الأبواب'),
                  for (final category in corpus.categories) ...[
                    _CategoryTile(
                      category: category,
                      progress: _progress,
                      arabicDigits: widget.arabicDigits,
                      onTap: () => _openCategory(category),
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                  ],
                ],
              ],
            );
          },
        ),
      );
}

/// The credit the section must carry: book, author, and the exact copy of
/// the text that shipped.
class _SourceCard extends StatelessWidget {
  const _SourceCard({required this.source});

  final AdhkarSource source;

  @override
  Widget build(BuildContext context) => SakinaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('المصدر', style: SakinaType.section),
            const SizedBox(height: SakinaSpacing.xs),
            Text(source.creditLine, style: SakinaType.body),
            const SizedBox(height: SakinaSpacing.xs),
            Text(adhkarReviewLineAr, style: SakinaType.body),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              'النص من نسخة رقمية موثّقة (${source.dataset})، '
              'مثبّتة على ${source.datasetCommit.substring(0, 7)} '
              'وبصمة ${source.datasetSha256.substring(0, 12)}…',
              style: SakinaType.caption.copyWith(color: context.palette.muted),
            ),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              'الترخيص: ${source.datasetLicense}.',
              style: SakinaType.caption.copyWith(color: context.palette.muted),
            ),
          ],
        ),
      );
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.progress,
    required this.arabicDigits,
    required this.onTap,
  });

  final AdhkarCategory category;
  final AdhkarProgress? progress;
  final bool arabicDigits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = progress?.completedIn(category) ?? 0;
    final total = category.items.length;
    final complete = done == total;
    return SakinaCard(
      padding: EdgeInsets.zero,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: SakinaSpacing.minTouch),
          padding: const EdgeInsets.symmetric(
            horizontal: SakinaSpacing.md,
            vertical: SakinaSpacing.md,
          ),
          child: Row(
            children: [
              Icon(
                complete ? Icons.check_circle : Icons.favorite_outline,
                color: complete ? context.palette.green : context.palette.muted,
              ),
              const SizedBox(width: SakinaSpacing.md),
              Expanded(
                child: Text(category.title, style: SakinaType.body),
              ),
              const SizedBox(width: SakinaSpacing.sm),
              Text(
                '${_number(done, arabicDigits)}/${_number(total, arabicDigits)}',
                style:
                    SakinaType.caption.copyWith(color: context.palette.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One category: every dhikr with its text, its repeat count, its
/// reference, and a counter that persists.
class AdhkarCategoryScreen extends StatefulWidget {
  const AdhkarCategoryScreen({
    super.key,
    required this.category,
    required this.progressStore,
    this.arabicDigits = true,
  });

  final AdhkarCategory category;
  final AdhkarProgressStore progressStore;
  final bool arabicDigits;

  @override
  State<AdhkarCategoryScreen> createState() => _AdhkarCategoryScreenState();
}

class _AdhkarCategoryScreenState extends State<AdhkarCategoryScreen> {
  AdhkarProgress? _progress;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final progress = await widget.progressStore.load();
    if (!mounted) return;
    setState(() => _progress = progress);
  }

  Future<void> _tap(Dhikr dhikr) async {
    if (_saving) return;
    _saving = true;
    try {
      final progress = await widget.progressStore.tap(dhikr);
      if (!mounted) return;
      setState(() => _progress = progress);
    } on Object {
      // A storage failure must not lose the tap the user just made; the
      // counter still moves on screen and the next tap retries the write.
      if (!mounted) return;
      setState(() =>
          _progress = (_progress ?? AdhkarProgress(day: '')).withTap(dhikr));
    } finally {
      _saving = false;
    }
  }

  Future<void> _reset() async {
    final progress = await widget.progressStore.resetCategory(widget.category);
    if (!mounted) return;
    setState(() => _progress = progress);
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final done = progress?.completedIn(widget.category) ?? 0;
    final total = widget.category.items.length;
    return Scaffold(
      appBar: AppBar(title: Text(widget.category.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: SakinaSpacing.page,
            vertical: SakinaSpacing.md,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_number(done, widget.arabicDigits)} من '
                    '${_number(total, widget.arabicDigits)} مكتمل النهارده',
                    style: SakinaType.caption.copyWith(
                      color: context.palette.muted,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: done == 0 ? null : _reset,
                  child: const Text('تصفير الباب'),
                ),
              ],
            ),
            const SizedBox(height: SakinaSpacing.sm),
            for (final dhikr in widget.category.items) ...[
              _DhikrCard(
                dhikr: dhikr,
                taps: progress?.tapsFor(dhikr.id) ?? 0,
                arabicDigits: widget.arabicDigits,
                onTap: () => _tap(dhikr),
              ),
              const SizedBox(height: SakinaSpacing.md),
            ],
          ],
        ),
      ),
    );
  }
}

class _DhikrCard extends StatelessWidget {
  const _DhikrCard({
    required this.dhikr,
    required this.taps,
    required this.arabicDigits,
    required this.onTap,
  });

  final Dhikr dhikr;
  final int taps;
  final bool arabicDigits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final remaining = dhikr.count - taps;
    final complete = remaining <= 0;
    return SakinaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dhikr.text,
            style: SakinaType.body.copyWith(fontSize: 19, height: 1.9),
          ),
          const SizedBox(height: SakinaSpacing.sm),
          Text(
            'المرجع: ${dhikr.reference}',
            style: SakinaType.caption.copyWith(color: context.palette.muted),
          ),
          const SizedBox(height: SakinaSpacing.md),
          Row(
            children: [
              Text(
                complete
                    ? 'تم'
                    : 'التكرار ${_number(dhikr.count, arabicDigits)} — '
                        'باقي ${_number(remaining, arabicDigits)}',
                style: SakinaType.caption.copyWith(
                  color: complete ? context.palette.green : context.palette.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: complete ? null : onTap,
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: SakinaSpacing.minTouch,
                    minWidth: SakinaSpacing.minTouch * 1.6,
                  ),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(
                    horizontal: SakinaSpacing.lg,
                  ),
                  decoration: BoxDecoration(
                    color:
                        complete ? context.palette.mint : context.palette.green,
                    borderRadius: BorderRadius.circular(SakinaRadius.md),
                  ),
                  child: Text(
                    complete ? 'تم ✓' : 'اذكر',
                    style: SakinaType.body.copyWith(
                      color:
                          complete ? context.palette.deepGreen : Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
