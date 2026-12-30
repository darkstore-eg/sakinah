import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'model.dart';
import 'pages.dart';

/// The credit line the KFGQPC terms call for. The Complex asks for no
/// specific wording; its site footer carries an all-rights-reserved line
/// naming it, so the app names the Complex, the edition and the source.
class QuranCredit extends StatelessWidget {
  const QuranCredit({super.key, required this.source, this.compact = false});
  final QuranSource source;
  final bool compact;

  static const String complexName = 'مجمع الملك فهد لطباعة المصحف الشريف';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'المصحف: $complexName',
        style: compact
            ? SakinaType.caption.copyWith(color: SakinaColors.muted)
            : SakinaType.body.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: SakinaSpacing.xs),
      Text(
        '${source.edition} — ${source.pageCount} صفحة، '
        '${source.ayahCount} آية، ${source.suraCount} سورة. '
        'النص المعتمد والخط من إصدارات المجمع، والاستخدام مسموح به '
        'مجانًا بما في ذلك البرمجيات والنشر.',
        style: SakinaType.caption.copyWith(color: SakinaColors.muted),
      ),
    ],
  );
}

/// The 114 suras, and search across the whole Quran.
///
/// The pages are vector outlines with no text layer, so this index and the
/// search below are what make the mushaf navigable and searchable at all.
class QuranIndexScreen extends StatefulWidget {
  const QuranIndexScreen({
    super.key,
    required this.text,
    required this.onOpenPage,
  });

  final QuranText text;

  /// Open the reader at this mushaf page.
  final void Function(int page) onOpenPage;

  @override
  State<QuranIndexScreen> createState() => _QuranIndexScreenState();
}

class _QuranIndexScreenState extends State<QuranIndexScreen> {
  final _query = TextEditingController();
  String _term = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hits = _term.trim().isEmpty
        ? const <SearchHit>[]
        : widget.text.search(_term);
    return Scaffold(
      appBar: AppBar(title: const Text('القرآن الكريم')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                SakinaSpacing.page,
                SakinaSpacing.sm,
                SakinaSpacing.page,
                SakinaSpacing.sm,
              ),
              child: TextField(
                controller: _query,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _term = value),
                decoration: InputDecoration(
                  hintText: 'ابحث في القرآن كله',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _term.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _query.clear();
                            setState(() => _term = '');
                          },
                        ),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(
              child: _term.trim().isEmpty ? _suraList() : _searchResults(hits),
            ),
          ],
        ),
      ),
    );
  }

  Widget _suraList() => ListView.builder(
    padding: const EdgeInsets.only(bottom: SakinaSpacing.lg),
    itemCount: widget.text.suras.length + 1,
    itemBuilder: (context, index) {
      if (index == widget.text.suras.length) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            SakinaSpacing.page,
            SakinaSpacing.lg,
            SakinaSpacing.page,
            SakinaSpacing.lg,
          ),
          child: QuranCredit(source: widget.text.source),
        );
      }
      final sura = widget.text.suras[index];
      return ListTile(
        minTileHeight: SakinaSpacing.minTouch,
        onTap: () => widget.onOpenPage(sura.firstPage),
        leading: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: SakinaColors.mint,
            shape: BoxShape.circle,
          ),
          child: Text('${sura.number}', style: SakinaType.caption),
        ),
        title: Text(
          sura.nameAr,
          style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${sura.ayahCount} آية • الجزء ${sura.juz}',
          style: SakinaType.caption.copyWith(color: SakinaColors.muted),
        ),
        trailing: Text(
          'صفحة ${sura.firstPage}',
          style: SakinaType.caption.copyWith(color: SakinaColors.muted),
        ),
      );
    },
  );

  Widget _searchResults(List<SearchHit> hits) {
    if (hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(SakinaSpacing.page),
        child: Text(
          'مفيش نتائج لـ«${_term.trim()}».',
          style: SakinaType.body.copyWith(color: SakinaColors.muted),
        ),
      );
    }
    return ListView.separated(
      itemCount: hits.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final ayah = hits[index].ayah;
        final sura = widget.text.surah(ayah.sura);
        return ListTile(
          minTileHeight: SakinaSpacing.minTouch,
          onTap: () => widget.onOpenPage(ayah.page),
          title: Text(
            ayah.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: SakinaType.body,
          ),
          subtitle: Text(
            '${sura?.nameAr ?? ''} • آية ${ayah.number} • صفحة ${ayah.page}',
            style: SakinaType.caption.copyWith(color: SakinaColors.muted),
          ),
        );
      },
    );
  }
}

/// The mushaf page itself, with page navigation and a jump to any sura.
class QuranReaderScreen extends StatefulWidget {
  const QuranReaderScreen({
    super.key,
    required this.text,
    this.pages = const AssetMushafPages(),
    this.initialPage = 1,
  });

  final QuranText text;
  final MushafPageSource pages;
  final int initialPage;

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.initialPage - 1,
  );
  late int _page = widget.initialPage;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    final target = page.clamp(1, widget.pages.pageCount);
    _controller.jumpToPage(target - 1);
    setState(() => _page = target);
  }

  Future<void> _pickSura() async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _SuraPicker(text: widget.text, currentPage: _page),
    );
    if (chosen != null) _goToPage(chosen);
  }

  void _showAyahAt(int line) {
    final ayat = widget.text.ayatAtLine(_page, line);
    if (ayat.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(SakinaSpacing.page),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final ayah in ayat) ...[
                Text(
                  '${widget.text.surah(ayah.sura)?.nameAr ?? ''} • '
                  'آية ${ayah.number}',
                  style: SakinaType.caption.copyWith(color: SakinaColors.muted),
                ),
                const SizedBox(height: SakinaSpacing.sm),
                SelectableText(ayah.text, style: SakinaType.title),
                const SizedBox(height: SakinaSpacing.md),
              ],
              Text(
                'صفحة $_page • سطر $line',
                style: SakinaType.caption.copyWith(color: SakinaColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surasHere = <String>{
      for (final ayah in widget.text.ayatOnPage(_page))
        widget.text.surah(ayah.sura)?.nameAr ?? '',
    }..remove('');
    return Scaffold(
      appBar: AppBar(
        title: Text(surasHere.isEmpty ? 'المصحف' : surasHere.join(' • ')),
        actions: [
          IconButton(
            tooltip: 'انتقل إلى سورة',
            onPressed: _pickSura,
            icon: const Icon(Icons.list_alt),
          ),
          IconButton(
            tooltip: 'عن المصحف',
            onPressed: () => showAboutDialog(
              context: context,
              applicationName: 'سَكينة',
              children: [QuranCredit(source: widget.text.source)],
            ),
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: widget.pages.pageCount,
                onPageChanged: (index) => setState(() => _page = index + 1),
                itemBuilder: (context, index) => _MushafPage(
                  asset: widget.pages.assetFor(index + 1),
                  onTapAt: (yFraction) => _showAyahAt(
                    widget.text.lineAt(
                      index + 1,
                      yFraction * mushafPageHeightPx,
                    ),
                  ),
                ),
              ),
            ),
            _PageBar(
              page: _page,
              pageCount: widget.pages.pageCount,
              onPrevious: () => _goToPage(_page - 1),
              onNext: () => _goToPage(_page + 1),
            ),
          ],
        ),
      ),
    );
  }
}

/// One page image, fitted to the viewport, pinch-zoomable, and tappable by
/// line so an ayah can be selected even though the artwork has no text.
class _MushafPage extends StatelessWidget {
  const _MushafPage({required this.asset, required this.onTapAt});
  final String asset;

  /// Where the tap landed, as a fraction of the page height.
  final void Function(double yFraction) onTapAt;

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    minScale: 1,
    maxScale: 4,
    child: LayoutBuilder(
      builder: (context, constraints) {
        var width = constraints.maxWidth;
        var height = width / mushafPageAspect;
        if (height > constraints.maxHeight) {
          height = constraints.maxHeight;
          width = height * mushafPageAspect;
        }
        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) =>
                  onTapAt((details.localPosition.dy / height).clamp(0.0, 1.0)),
              child: Image.asset(
                asset,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                semanticLabel: 'صفحة المصحف',
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _PageBar extends StatelessWidget {
  const _PageBar({
    required this.page,
    required this.pageCount,
    required this.onPrevious,
    required this.onNext,
  });
  final int page;
  final int pageCount;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: SakinaSpacing.page,
      vertical: SakinaSpacing.sm,
    ),
    color: SakinaColors.sand,
    child: Row(
      children: [
        IconButton(
          onPressed: page > 1 ? onNext : null,
          tooltip: 'الصفحة التالية',
          icon: const Icon(Icons.chevron_right),
        ),
        Expanded(
          child: Text(
            'صفحة $page من $pageCount',
            textAlign: TextAlign.center,
            style: SakinaType.caption.copyWith(color: SakinaColors.muted),
          ),
        ),
        IconButton(
          onPressed: page < pageCount ? onPrevious : null,
          tooltip: 'الصفحة السابقة',
          icon: const Icon(Icons.chevron_left),
        ),
      ],
    ),
  );
}

class _SuraPicker extends StatelessWidget {
  const _SuraPicker({required this.text, required this.currentPage});
  final QuranText text;
  final int currentPage;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.75,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(SakinaSpacing.md),
          child: Text('انتقل إلى سورة', style: SakinaType.section),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: text.suras.length,
            itemBuilder: (context, index) {
              final sura = text.suras[index];
              return ListTile(
                minTileHeight: SakinaSpacing.minTouch,
                onTap: () => Navigator.of(context).pop(sura.firstPage),
                title: Text(sura.nameAr, style: SakinaType.body),
                subtitle: Text(
                  '${sura.ayahCount} آية • صفحة ${sura.firstPage}',
                  style: SakinaType.caption.copyWith(color: SakinaColors.muted),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
