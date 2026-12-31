import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'audio/recitation.dart';
import 'model.dart';
import 'pages.dart';
import 'saved.dart';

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
            ? SakinaType.caption.copyWith(color: context.palette.muted)
            : SakinaType.body.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: SakinaSpacing.xs),
      Text(
        '${source.edition} — ${source.pageCount} صفحة، '
        '${source.ayahCount} آية، ${source.suraCount} سورة. '
        'النص المعتمد والخط من إصدارات المجمع، والاستخدام مسموح به '
        'مجانًا بما في ذلك البرمجيات والنشر.',
        style: SakinaType.caption.copyWith(color: context.palette.muted),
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
    this.saved,
    this.lastPage,
    this.onOpenRecitations,
  });

  final QuranText text;

  /// Open the reader at this mushaf page.
  /// Open the reader. [sura] is set when the tap was on a sura, so the reader
  /// knows which sura to play even when several start on the same page.
  final void Function(int page, {int? sura}) onOpenPage;

  /// The saved ayat, when this build keeps them. Null hides the saved list
  /// and the save button, instead of offering a list that cannot persist.
  final SavedAyat? saved;

  /// The page the reader stopped on last time, or null when there is no
  /// history yet. Shown as one card at the top of the index so the reader
  /// resumes in one tap instead of hunting for the page.
  final int? lastPage;

  /// Opens the recitations section. Null hides the card, so a build with no
  /// audio wiring shows no door into a room that is not there.
  final VoidCallback? onOpenRecitations;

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
      appBar: AppBar(
        title: const Text('القرآن الكريم'),
        actions: [
          if (widget.saved case final saved?)
            IconButton(
              tooltip: 'الآيات المحفوظة',
              onPressed: () => _openSaved(saved),
              icon: const Icon(Icons.bookmarks_outlined),
            ),
        ],
      ),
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

  /// The saved list, newest first, with a way back to each ayah's page.
  void _openSaved(SavedAyat saved) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SavedAyatScreen(
          text: widget.text,
          saved: saved,
          onOpenPage: widget.onOpenPage,
        ),
      ),
    );
  }

  Widget _suraList() {
    final lastPage = widget.lastPage;
    final recitations = widget.onOpenRecitations != null;
    final header = (lastPage == null ? 0 : 1) + (recitations ? 1 : 0);
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: SakinaSpacing.lg),
      itemCount: widget.text.suras.length + 1 + header,
      itemBuilder: (context, index) {
        var slot = index;
        if (recitations) {
          if (slot == 0) return _recitationsCard();
          slot -= 1;
        }
        if (lastPage != null && slot == 0) return _continueCard(lastPage);
        final position = slot - (lastPage == null ? 0 : 1);
        if (position == widget.text.suras.length) {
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
        final sura = widget.text.suras[position];
        return ListTile(
          minTileHeight: SakinaSpacing.minTouch,
          onTap: () => widget.onOpenPage(sura.firstPage, sura: sura.number),
          leading: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.palette.mint,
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
            style: SakinaType.caption.copyWith(color: context.palette.muted),
          ),
          trailing: Text(
            'صفحة ${sura.firstPage}',
            style: SakinaType.caption.copyWith(color: context.palette.muted),
          ),
        );
      },
    );
  }

  Widget _searchResults(List<SearchHit> hits) {
    if (hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(SakinaSpacing.page),
        child: Text(
          'مفيش نتائج لـ«${_term.trim()}».',
          style: SakinaType.body.copyWith(color: context.palette.muted),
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
            style: SakinaType.caption.copyWith(color: context.palette.muted),
          ),
        );
      },
    );
  }

  /// «تلاوات القرآن»: the door into the recitations section, above the sura
  /// list. It says what is behind it: eight reciters, and the choice between
  /// streaming and downloading.
  Widget _recitationsCard() => Padding(
    padding: const EdgeInsets.fromLTRB(
      SakinaSpacing.page,
      SakinaSpacing.sm,
      SakinaSpacing.page,
      SakinaSpacing.xs,
    ),
    child: SakinaCard(
      child: Row(
        children: [
          Icon(Icons.headphones, color: context.palette.deepGreen),
          const SizedBox(width: SakinaSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'تلاوات القرآن',
                  style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  'ثمانية قراء • اسمع من الإنترنت أو نزّل السورة',
                  style: SakinaType.caption.copyWith(
                    color: context.palette.muted,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: widget.onOpenRecitations,
            child: const Text('افتح'),
          ),
        ],
      ),
    ),
  );

  /// «كمّل قراءتك»: the page the reader stopped on, above the sura list, so
  /// resuming costs one tap instead of a search through 604 pages.
  Widget _continueCard(int page) {
    final sura = widget.text.surah(widget.text.surahAtPage(page));
    final where = sura == null ? 'صفحة $page' : 'صفحة $page • ${sura.nameAr}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SakinaSpacing.page,
        SakinaSpacing.sm,
        SakinaSpacing.page,
        SakinaSpacing.xs,
      ),
      child: SakinaCard(
        child: Row(
          children: [
            Icon(Icons.menu_book, color: context.palette.deepGreen),
            const SizedBox(width: SakinaSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'كمّل قراءتك',
                    style: SakinaType.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    where,
                    style: SakinaType.caption.copyWith(
                      color: context.palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => widget.onOpenPage(page, sura: sura?.number),
              child: const Text('افتح'),
            ),
          ],
        ),
      ),
    );
  }
}

/// «الآيات المحفوظة»: every ayah the reader saved, newest first, each one a
/// tap away from its page in the mushaf.
class SavedAyatScreen extends StatelessWidget {
  const SavedAyatScreen({
    super.key,
    required this.text,
    required this.saved,
    required this.onOpenPage,
  });

  final QuranText text;
  final SavedAyat saved;
  final void Function(int page, {int? sura}) onOpenPage;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الآيات المحفوظة')),
    body: SafeArea(
      child: AnimatedBuilder(
        animation: saved,
        builder: (context, _) {
          final ayat = saved.ayat;
          if (ayat.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(SakinaSpacing.page),
              child: Text(
                'مفيش آيات محفوظة لسه. من أي آية في المصحف اضغط «احفظ الآية»، '
                'وهتلاقيها هنا.',
                style: SakinaType.body.copyWith(color: context.palette.muted),
              ),
            );
          }
          return ListView.separated(
            itemCount: ayat.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final ayah = ayat[index];
              final sura = text.surah(ayah.sura);
              return ListTile(
                minTileHeight: SakinaSpacing.minTouch,
                onTap: () => onOpenPage(ayah.page, sura: ayah.sura),
                title: Text(
                  ayah.text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: SakinaType.body,
                ),
                subtitle: Text(
                  '${sura?.nameAr ?? ''} • آية ${ayah.number} • '
                  'صفحة ${ayah.page}',
                  style: SakinaType.caption.copyWith(
                    color: context.palette.muted,
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'شيل من المحفوظة',
                  icon: const Icon(Icons.bookmark_remove_outlined),
                  onPressed: () => saved.toggle(ayah),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

/// The mushaf page itself, with page navigation and a jump to any sura.
class QuranReaderScreen extends StatefulWidget {
  const QuranReaderScreen({
    super.key,
    required this.text,
    this.pages = const AssetMushafPages(),
    this.initialPage = 1,
    this.initialSurah,
    this.recitation,
    this.saved,
    this.onTafsir,
    this.onPageChanged,
  });

  final QuranText text;
  final MushafPageSource pages;
  final int initialPage;

  /// The sura the reader was opened for, when it was opened from the index.
  /// A page can hold the start of more than one sura (page 604 holds 112, 113
  /// and 114), so the page alone cannot say which one the reader meant.
  final int? initialSurah;

  /// Recitation audio. Null keeps the reader text-only (tests, and any build
  /// without an audio player); the page, the text and search are unaffected.
  final RecitationController? recitation;

  /// The saved ayat, when this build keeps them. Null hides the save button
  /// rather than offering one that cannot persist.
  final SavedAyat? saved;

  /// Opens the tafsir of one ayah, with the name of its sura for the
  /// heading. Null in a build with no tafsir at all (tests, and any build
  /// without the packs package); the button is then not offered, instead of
  /// one that opens nothing.
  final void Function(Ayah ayah, String suraName)? onTafsir;

  /// Every page the reader lands on, so the app can remember where the
  /// reader stopped. Called once when the reader opens, then on every page
  /// change.
  final void Function(int page, int surah)? onPageChanged;

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.initialPage - 1,
  );
  late int _page = widget.initialPage;
  late int _surah =
      widget.initialSurah ?? widget.text.surahAtPage(widget.initialPage);

  @override
  void initState() {
    super.initState();
    // After the first frame: the host that hears this may rebuild its own
    // screen, and that must not happen while this route is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) => _reportPage());
  }

  /// The position last handed to the app. A page turn can arrive twice (the
  /// button jumps and the PageView reports it), and the app writes what it
  /// hears to the device: report each position once.
  int? _reportedPage;
  int? _reportedSurah;

  void _reportPage() {
    if (!mounted) return;
    if (_reportedPage == _page && _reportedSurah == _surah) return;
    _reportedPage = _page;
    _reportedSurah = _surah;
    widget.onPageChanged?.call(_page, _surah);
  }

  @override
  void dispose() {
    // Leaving the reader stops the audio: nothing plays in the background
    // behind the prayer times or the qibla.
    widget.recitation?.stop();
    _controller.dispose();
    super.dispose();
  }

  void _goToPage(int page, {int? surah}) {
    final target = page.clamp(1, widget.pages.pageCount);
    _controller.jumpToPage(target - 1);
    setState(() {
      _page = target;
      _surah = surah ?? widget.text.surahAtPage(target);
    });
    _reportPage();
  }

  Future<void> _pickSura() async {
    final chosen = await showModalBottomSheet<Surah>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _SuraPicker(text: widget.text, currentPage: _page),
    );
    if (chosen != null) _goToPage(chosen.firstPage, surah: chosen.number);
  }

  Future<void> _toggleAudio(RecitationState audio) async {
    final recitation = widget.recitation!;
    if (audio.isPlaying) {
      await recitation.pause();
      return;
    }
    final surah = _surahOfPage(_page);
    // A leftover ayah belongs to the sura it was read in; carrying its number
    // into another sura would seek to a different verse with the same number.
    final ayah = audio.surah == surah ? audio.ayah : null;
    await recitation.play(surah: surah, ayah: ayah);
  }

  /// The sura the play button starts: the one the reader was opened for or
  /// last moved to, never "whatever the first ayah of the page belongs to".
  /// A page can hold the end of one sura and the start of the next — page 293
  /// opens with al-Isra 105 and al-Kahf begins on it — which is exactly how
  /// pressing play on al-Kahf used to recite al-Isra.
  int _surahOfPage(int page) => _surah;

  Future<void> _pickReciter() async {
    final recitation = widget.recitation!;
    final chosen = await showModalBottomSheet<Reciter>(
      context: context,
      builder: (context) => _ReciterPicker(
        reciters: recitation.reciters,
        selected: recitation.reciter,
      ),
    );
    if (chosen != null) recitation.selectReciter(chosen);
  }

  void _showAyahAt(int line) {
    final ayat = widget.text.ayatAtLine(_page, line);
    if (ayat.isEmpty) return;
    final saved = widget.saved;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        Widget content() => SafeArea(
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
                    style: SakinaType.caption.copyWith(
                      color: sheetContext.palette.muted,
                    ),
                  ),
                  const SizedBox(height: SakinaSpacing.sm),
                  SelectableText(ayah.text, style: SakinaType.title),
                  if (widget.recitation != null ||
                      saved != null ||
                      widget.onTafsir != null)
                    Wrap(
                      children: [
                        if (widget.onTafsir != null)
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              widget.onTafsir!(
                                ayah,
                                widget.text.surah(ayah.sura)?.nameAr ?? '',
                              );
                            },
                            icon: const Icon(Icons.menu_book_outlined),
                            label: const Text('تفسير'),
                          ),
                        if (widget.recitation != null)
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              widget.recitation!.play(
                                surah: ayah.sura,
                                ayah: ayah.number,
                              );
                            },
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('شغّل من الآية دي'),
                          ),
                        if (saved != null)
                          TextButton.icon(
                            onPressed: () =>
                                _toggleSaved(sheetContext, saved, ayah),
                            icon: Icon(
                              saved.contains(ayah)
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                            ),
                            label: Text(
                              saved.contains(ayah) ? 'محفوظة' : 'احفظ الآية',
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: SakinaSpacing.md),
                ],
                Text(
                  'صفحة $_page • سطر $line',
                  style: SakinaType.caption.copyWith(
                    color: sheetContext.palette.muted,
                  ),
                ),
              ],
            ),
          ),
        );
        // The sheet is a route of its own: it has to listen to the saved list
        // to repaint the button when an ayah is saved or removed.
        if (saved == null) return content();
        return AnimatedBuilder(animation: saved, builder: (_, _) => content());
      },
    );
  }

  /// Saves or removes one ayah, and says so when the device could not keep
  /// it. The button itself is the confirmation on the way that works.
  Future<void> _toggleSaved(
    BuildContext context,
    SavedAyat saved,
    Ayah ayah,
  ) async {
    final state = await saved.toggle(ayah);
    if (state != null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تعذّر الحفظ على الجهاز')));
  }

  @override
  Widget build(BuildContext context) {
    final recitation = widget.recitation;
    if (recitation == null) return _buildReader(context, null);
    return AnimatedBuilder(
      animation: recitation,
      builder: (context, _) => _buildReader(context, recitation.state),
    );
  }

  Widget _buildReader(BuildContext context, RecitationState? audio) {
    final surasHere = <String>{
      for (final ayah in widget.text.ayatOnPage(_page))
        widget.text.surah(ayah.sura)?.nameAr ?? '',
    }..remove('');
    final playingAyah = audio?.ayah;
    final playingSura = audio?.surah;
    final highlight = playingAyah == null
        ? null
        : widget.text
              .ayatOnPage(_page)
              .where(
                (a) =>
                    a.number == playingAyah &&
                    (playingSura == null || a.sura == playingSura),
              )
              .firstOrNull;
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
              applicationName: kAppNameAr,
              children: [
                QuranCredit(source: widget.text.source),
                if (widget.recitation != null) ...[
                  const SizedBox(height: SakinaSpacing.md),
                  RecitationCredit(
                    reciter: widget.recitation!.reciter?.label ?? '—',
                  ),
                ],
              ],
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
                onPageChanged: (index) {
                  setState(() {
                    _page = index + 1;
                    _surah = widget.text.surahAtPage(index + 1);
                  });
                  _reportPage();
                },
                itemBuilder: (context, index) => _MushafPage(
                  asset: widget.pages.assetFor(index + 1),
                  centers: widget.text.lineCenters.isEmpty
                      ? const <int>[]
                      : widget.text.lineCenters[index],
                  highlight: index + 1 == _page ? highlight : null,
                  onTapAt: (yFraction) => _showAyahAt(
                    widget.text.lineAt(
                      index + 1,
                      yFraction * mushafPageHeightPx,
                    ),
                  ),
                ),
              ),
            ),
            if (widget.recitation != null && audio != null)
              _RecitationBar(
                state: audio,
                reciters: widget.recitation!.reciters,
                onPlayPause: () => _toggleAudio(audio),
                onPickReciter: _pickReciter,
                onStop: () => widget.recitation!.stop(),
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
  const _MushafPage({
    required this.asset,
    required this.onTapAt,
    this.centers = const <int>[],
    this.highlight,
  });
  final String asset;

  /// Where the tap landed, as a fraction of the page height.
  final void Function(double yFraction) onTapAt;

  /// The measured y of each text line on this page, in page-image pixels.
  final List<int> centers;

  /// The ayah the recitation is on, drawn as a band over its lines.
  final Ayah? highlight;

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
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (highlight != null && centers.length == linesPerPage)
                  Positioned(
                    top:
                        _bandTop(highlight!, centers) /
                        mushafPageHeightPx *
                        height,
                    left: 0,
                    right: 0,
                    height:
                        (_bandBottom(highlight!, centers) -
                            _bandTop(highlight!, centers)) /
                        mushafPageHeightPx *
                        height,
                    child: const _AyahBand(),
                  ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) => onTapAt(
                    (details.localPosition.dy / height).clamp(0.0, 1.0),
                  ),
                  child: Image.asset(
                    asset,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                    semanticLabel: 'صفحة المصحف',
                  ),
                ),
              ],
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
    color: context.palette.sand,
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
            style: SakinaType.caption.copyWith(color: context.palette.muted),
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
                  style: SakinaType.caption.copyWith(
                    color: context.palette.muted,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

/// A translucent band over the lines an ayah occupies. It is positioned by
/// its caller, from the line centres measured on the page itself.
class _AyahBand extends StatelessWidget {
  const _AyahBand();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      decoration: BoxDecoration(
        color: context.palette.gold.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(SakinaRadius.sm),
        border: Border.all(color: context.palette.gold.withValues(alpha: 0.5)),
      ),
    ),
  );
}

double _lineGap(List<int> centers) {
  if (centers.length < 2) return 115;
  var total = 0;
  for (var i = 1; i < centers.length; i++) {
    total += centers[i] - centers[i - 1];
  }
  return total / (centers.length - 1);
}

double _bandTop(Ayah ayah, List<int> centers) {
  final gap = _lineGap(centers);
  final first = centers[(ayah.firstLine - 1).clamp(0, centers.length - 1)];
  return (first - gap * 0.45).clamp(0.0, mushafPageHeightPx.toDouble());
}

double _bandBottom(Ayah ayah, List<int> centers) {
  final gap = _lineGap(centers);
  final last = centers[(ayah.lastLine - 1).clamp(0, centers.length - 1)];
  return (last + gap * 0.55).clamp(0.0, mushafPageHeightPx.toDouble());
}

/// The play bar: who is reciting, what is playing, and the transport.
class _RecitationBar extends StatelessWidget {
  const _RecitationBar({
    required this.state,
    required this.reciters,
    required this.onPlayPause,
    required this.onPickReciter,
    required this.onStop,
  });

  final RecitationState state;
  final List<Reciter> reciters;
  final VoidCallback onPlayPause;
  final VoidCallback onPickReciter;
  final VoidCallback onStop;

  String get _statusLine {
    if (state.message != null) return state.message!;
    if (state.isBusy) return 'بنجهّز التلاوة…';
    if (state.ayah != null) return 'آية ${state.ayah}';
    return 'استمع';
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: SakinaSpacing.sm,
      vertical: SakinaSpacing.xs,
    ),
    color: context.palette.mint,
    child: Row(
      children: [
        IconButton(
          tooltip: state.isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
          onPressed: state.isBusy ? null : onPlayPause,
          icon: Icon(
            state.isPlaying ? Icons.pause_circle : Icons.play_circle,
            color: context.palette.deepGreen,
            size: 32,
          ),
        ),
        Expanded(
          child: InkWell(
            onTap: onPickReciter,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.reciter?.label ?? 'اختار قارئ',
                    style: SakinaType.caption.copyWith(
                      color: context.palette.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _statusLine,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: SakinaType.caption.copyWith(
                      color: state.status == RecitationStatus.error
                          ? context.palette.danger
                          : context.palette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (state.status != RecitationStatus.idle)
          IconButton(
            tooltip: 'إنهاء',
            onPressed: onStop,
            icon: Icon(Icons.close, color: context.palette.muted),
          ),
      ],
    ),
  );
}

class _ReciterPicker extends StatelessWidget {
  const _ReciterPicker({required this.reciters, required this.selected});
  final List<Reciter> reciters;
  final Reciter? selected;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(SakinaSpacing.md),
          child: Text('القارئ', style: SakinaType.section),
        ),
        for (final reciter in reciters)
          ListTile(
            minTileHeight: SakinaSpacing.minTouch,
            title: Text(reciter.label, style: SakinaType.body),
            subtitle: Text(
              'مرتل • حفص عن عاصم',
              style: SakinaType.caption.copyWith(color: context.palette.muted),
            ),
            trailing: reciter.code == selected?.code
                ? Icon(Icons.check, color: context.palette.green)
                : null,
            onTap: () => Navigator.of(context).pop(reciter),
          ),
        Padding(
          padding: const EdgeInsets.all(SakinaSpacing.md),
          child: Text(
            'الصوت من mp3quran.net',
            style: SakinaType.caption.copyWith(color: context.palette.muted),
          ),
        ),
      ],
    ),
  );
}

/// The audio credit the app carries alongside the Complex's: the reciter by
/// name, and mp3quran.net as the source of the recording.
class RecitationCredit extends StatelessWidget {
  const RecitationCredit({super.key, required this.reciter});
  final String reciter;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'التلاوة: $reciter',
        style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: SakinaSpacing.xs),
      Text(
        'الصوت من mp3quran.net، ويُبثّ من خوادمهم مباشرة؛ التطبيق مش بيحتفظ '
        'بنسخة من التسجيل.',
        style: SakinaType.caption.copyWith(color: context.palette.muted),
      ),
    ],
  );
}
