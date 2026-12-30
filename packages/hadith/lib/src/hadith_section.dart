import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'dataset.dart';
import 'hadith.dart';
import 'palette.dart';
import 'hadith_detail_screen.dart';
import 'index.dart';
import 'library.dart';
import 'share_text.dart';
import 'store.dart';
import 'widgets.dart';

/// Which list the section is showing.
enum HadithTab { browse, saved }

/// «الأحاديث النبوية» — the seven collections, book by book, with the text,
/// its rulings, its source and its honest verification state.
///
/// The library is bundled but loaded one book at a time: opening a book reads
/// that book's asset and drops the previous one, so the section never holds
/// seven collections' worth of text in memory.
class SakinaHadithSection extends StatefulWidget {
  const SakinaHadithSection({
    super.key,
    required this.library,
    required this.savedStore,
    this.onOpenSource,
    this.onShare,
  });

  final BundledHadithLibrary library;
  final HadithSavedStore savedStore;

  /// Opens the original source link. Null when this build cannot open a
  /// link; the URL is still shown on every hadith.
  final void Function(String url)? onOpenSource;

  /// Hands the hadith's share text to the platform share sheet.
  final void Function(String text)? onShare;

  @override
  State<SakinaHadithSection> createState() => _SakinaHadithSectionState();
}

class _SakinaHadithSectionState extends State<SakinaHadithSection> {
  HadithIndex? _index;
  String? _error;
  bool _absent = false;
  Set<String> _saved = <String>{};
  HadithTab _tab = HadithTab.browse;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final index = await widget.library.loadIndex();
      if (!mounted) return;
      setState(() => _index = index);
    } on HadithLibraryAbsent {
      if (!mounted) return;
      setState(() => _absent = true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    }
    await _loadSaved();
  }

  Future<void> _loadSaved() async {
    Set<String> saved;
    try {
      saved = await widget.savedStore.load();
    } on Object {
      saved = <String>{};
    }
    if (!mounted) return;
    setState(() => _saved = saved);
  }

  Future<void> _toggleSaved(Hadith hadith) async {
    final next = {..._saved};
    if (!next.remove(hadith.id)) next.add(hadith.id);
    try {
      await widget.savedStore.save(next);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذّر الحفظ على الجهاز')));
      return;
    }
    if (!mounted) return;
    setState(() => _saved = next);
  }

  void _share(Hadith hadith) => widget.onShare?.call(buildShareText(hadith));

  void _open(Hadith hadith) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HadithDetailScreen(
          hadith: hadith,
          onOpenSource: widget.onOpenSource,
          onShare: widget.onShare == null ? null : _share,
          onToggleSave: _toggleSaved,
          saved: _saved.contains(hadith.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            SakinaSpacing.page,
            SakinaSpacing.lg,
            SakinaSpacing.page,
            SakinaSpacing.xl,
          ),
          children: [
            const Text('الأحاديث النبوية', style: SakinaType.title),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              'نصوص منقولة كما هي من مصادرها، بأحكامها وتخريجها ورابط كل حديث.',
              style: SakinaType.caption.copyWith(
                color: paletteOf(context).muted,
              ),
            ),
            const SizedBox(height: SakinaSpacing.lg),
            ..._body(),
          ],
        ),
      ),
    ),
  );

  List<Widget> _body() {
    final error = _error;
    if (error != null) {
      return [
        SakinaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'بيانات الأحاديث مش صالحة',
                style: SakinaType.section.copyWith(
                  color: paletteOf(context).danger,
                ),
              ),
              const SizedBox(height: SakinaSpacing.sm),
              Text(error, style: SakinaType.body),
            ],
          ),
        ),
      ];
    }
    if (_absent) return _absentBody();
    final index = _index;
    if (index == null) {
      return const [
        SakinaCard(
          child: Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: SakinaSpacing.md),
              Text('بنقرأ فهرس الأحاديث…', style: SakinaType.body),
            ],
          ),
        ),
      ];
    }
    return [
      _summary(index),
      const SizedBox(height: SakinaSpacing.md),
      SegmentedButton<HadithTab>(
        segments: [
          ButtonSegment(
            value: HadithTab.browse,
            label: Text('تصفح', style: SakinaType.caption),
          ),
          ButtonSegment(
            value: HadithTab.saved,
            label: Text('المحفوظة', style: SakinaType.caption),
          ),
        ],
        selected: {_tab},
        showSelectedIcon: false,
        onSelectionChanged: (selection) =>
            setState(() => _tab = selection.first),
      ),
      const SizedBox(height: SakinaSpacing.md),
      if (_tab == HadithTab.browse)
        for (final collection in index.collections)
          Padding(
            padding: const EdgeInsets.only(bottom: SakinaSpacing.sm),
            child: SakinaCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                minTileHeight: SakinaSpacing.minTouch,
                leading: Icon(
                  Icons.auto_stories_outlined,
                  color: paletteOf(context).green,
                ),
                title: Text(
                  collection.nameAr,
                  style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${collection.hadiths} حديث · ${collection.books.length} كتاب',
                  style: SakinaType.caption.copyWith(
                    color: paletteOf(context).muted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_left,
                  color: paletteOf(context).muted,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _CollectionScreen(
                      library: widget.library,
                      collection: collection,
                      onOpenHadith: _open,
                    ),
                  ),
                ),
              ),
            ),
          )
      else
        _SavedList(
          library: widget.library,
          index: index,
          ids: _saved,
          onOpenHadith: _open,
        ),
    ];
  }

  /// The build carries the section but not the data. This is deliberate and
  /// it says so, instead of looking broken.
  List<Widget> _absentBody() => const [
    SakinaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('المجموعات لسه بتتحمّل', style: SakinaType.section),
          SizedBox(height: SakinaSpacing.sm),
          Text(
            'القسم مبني بالكامل — التصفح والبحث والأحكام والمصادر وحالات '
            'التحقق — لكن نصوص الأحاديث بتدخل كحزمة بيانات منفصلة مع أصلها '
            'وترخيصها، ومش مرفقة في النسخة دي لسه.',
            style: SakinaType.body,
          ),
          SizedBox(height: SakinaSpacing.sm),
          Text(
            'مش بنعرض نص تجريبي ولا حديث من غير مصدره، فالقسم بيفضل فاضي '
            'لحد ما البيانات تيجي.',
            style: SakinaType.caption,
          ),
        ],
      ),
    ),
  ];

  Widget _summary(HadithIndex index) => SakinaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${index.hadiths} حديث · ${index.collections.length} مجموعة · '
          '${index.books} كتاب',
          style: SakinaType.section,
        ),
        const SizedBox(height: SakinaSpacing.xs),
        Text(
          'الإصدار ${index.datasetVersion}. كل حديث هنا حالته «غير متحقَّق منه»: '
          'النصوص منقولة عن مصدر مفتوح ولم يراجعها مراجع شرعي داخل التطبيق.',
          style: SakinaType.caption.copyWith(color: paletteOf(context).muted),
        ),
        const SizedBox(height: SakinaSpacing.sm),
        TextButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AboutSourcesScreen(index: index),
            ),
          ),
          icon: const Icon(Icons.info_outline, size: 18),
          label: const Text('عن المصادر'),
          style: TextButton.styleFrom(
            foregroundColor: paletteOf(context).deepGreen,
            minimumSize: const Size(SakinaSpacing.minTouch, 40),
          ),
        ),
      ],
    ),
  );
}

/// Where the data comes from, in the app, in full.
class AboutSourcesScreen extends StatelessWidget {
  const AboutSourcesScreen({super.key, required this.index});

  final HadithIndex index;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('عن مصادر الأحاديث')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            SakinaSpacing.page,
            SakinaSpacing.md,
            SakinaSpacing.page,
            SakinaSpacing.xl,
          ),
          children: [
            SakinaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('من أين جاءت النصوص', style: SakinaType.section),
                  const SizedBox(height: SakinaSpacing.sm),
                  const Text(
                    'النصوص العربية والأرقام وأسماء الكتب والأبواب من مجموعة '
                    'مفتوحة على GitHub اسمها fawazahmed0/hadith-api، منشورة '
                    'برخصة The Unlicense (الملك العام). المجموعة تنقل النص عن '
                    'sunnah.com.',
                    style: SakinaType.body,
                  ),
                  const SizedBox(height: SakinaSpacing.sm),
                  const Text(
                    'الأحكام المذكورة تحت كل حديث منقولة عن العلماء أصحابها '
                    'كما وردت في المصدر: الحكم منقول عن فلان، وليس حكمًا من '
                    'التطبيق ولا مراجعة عملناها.',
                    style: SakinaType.body,
                  ),
                  const SizedBox(height: SakinaSpacing.sm),
                  const Text(
                    'حالة كل حديث «غير متحقَّق منه»: لم يراجع أي مراجع شرعي هذه '
                    'النسخة داخل التطبيق. المنصة التي يراجعها مراجع شرعي، لو '
                    'دخلت، تأخذ حالتها الخاصة باسمها ولا تُعمَّم على غيرها.',
                    style: SakinaType.body,
                  ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.md),
            SakinaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('بنود الرخصة المسجلة', style: SakinaType.section),
                  const SizedBox(height: SakinaSpacing.sm),
                  for (final licence in index.licences) ...[
                    Text(
                      'المصدر: ${licence.sourceName}',
                      style: SakinaType.body.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.xs),
                    Text(licence.basis, style: SakinaType.body),
                    const SizedBox(height: SakinaSpacing.xs),
                    Text(
                      'منحها: ${licence.grantedBy} — '
                      '${formatDate(licence.grantedOn)}',
                      style: SakinaType.caption.copyWith(
                        color: paletteOf(context).muted,
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                  ],
                  Text(
                    'الفهرس: ${index.datasetId} — الإصدار ${index.datasetVersion}',
                    style: SakinaType.caption.copyWith(
                      color: paletteOf(context).muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.md),
            SakinaCard(
              child: Text(
                'روابط الأحاديث: الرابط بيفتح صفحة الحديث على sunnah.com لما '
                'يكون رقمه متحققًا، وغير كده بيفتح صفحة المجموعة نفسها — '
                'رابط غلط في نص ديني أسوأ من مفيش رابط.',
                style: SakinaType.caption.copyWith(
                  color: paletteOf(context).muted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The books of one collection, from the manifest (no hadith text loaded).
class _CollectionScreen extends StatelessWidget {
  const _CollectionScreen({
    required this.library,
    required this.collection,
    required this.onOpenHadith,
  });

  final BundledHadithLibrary library;
  final HadithCollectionEntry collection;
  final void Function(Hadith hadith) onOpenHadith;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: Text(collection.nameAr, style: SakinaType.section)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            SakinaSpacing.page,
            SakinaSpacing.md,
            SakinaSpacing.page,
            SakinaSpacing.xl,
          ),
          children: [
            Text(
              '${collection.hadiths} حديث · ${collection.books.length} كتاب',
              style: SakinaType.caption.copyWith(
                color: paletteOf(context).muted,
              ),
            ),
            const SizedBox(height: SakinaSpacing.md),
            for (final book in collection.books)
              Padding(
                padding: const EdgeInsets.only(bottom: SakinaSpacing.sm),
                child: SakinaCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    minTileHeight: SakinaSpacing.minTouch,
                    title: Text(
                      book.name ?? 'بدون باب في المصدر',
                      style: SakinaType.body.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${book.hadiths} حديث · أرقام ${book.first}–${book.last}',
                      style: SakinaType.caption.copyWith(
                        color: paletteOf(context).muted,
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_left,
                      color: paletteOf(context).muted,
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _BookScreen(
                          library: library,
                          book: book,
                          collectionName: collection.nameAr,
                          onOpenHadith: onOpenHadith,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// One book: loads its hadiths on open, and searches inside them.
class _BookScreen extends StatefulWidget {
  const _BookScreen({
    required this.library,
    required this.book,
    required this.collectionName,
    required this.onOpenHadith,
  });

  final BundledHadithLibrary library;
  final HadithBookEntry book;
  final String collectionName;
  final void Function(Hadith hadith) onOpenHadith;

  @override
  State<_BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<_BookScreen> {
  final _query = TextEditingController();
  HadithDataset? _dataset;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final dataset = await widget.library.openBook(widget.book.id);
      if (!mounted) return;
      setState(() => _dataset = dataset);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dataset = _dataset;
    final error = _error;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.book.name ?? 'بدون باب في المصدر',
            style: SakinaType.section,
          ),
        ),
        body: SafeArea(
          child: error != null
              ? Padding(
                  padding: const EdgeInsets.all(SakinaSpacing.page),
                  child: SakinaCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تعذّر فتح الكتاب',
                          style: SakinaType.section.copyWith(
                            color: paletteOf(context).danger,
                          ),
                        ),
                        const SizedBox(height: SakinaSpacing.sm),
                        Text(error, style: SakinaType.body),
                      ],
                    ),
                  ),
                )
              : dataset == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    SakinaSpacing.page,
                    SakinaSpacing.md,
                    SakinaSpacing.page,
                    SakinaSpacing.xl,
                  ),
                  children: [
                    Text(
                      '${widget.collectionName} · ${widget.book.hadiths} حديث',
                      style: SakinaType.caption.copyWith(
                        color: paletteOf(context).muted,
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                    SakinaCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: SakinaSpacing.md,
                        vertical: SakinaSpacing.xs,
                      ),
                      child: TextField(
                        key: const Key('hadith-search'),
                        controller: _query,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'ابحث في الكتاب المفتوح',
                          hintStyle: SakinaType.caption.copyWith(
                            color: paletteOf(context).muted,
                          ),
                          icon: Icon(
                            Icons.search,
                            color: paletteOf(context).green,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.md),
                    ..._content(dataset),
                  ],
                ),
        ),
      ),
    );
  }

  List<Widget> _content(HadithDataset dataset) {
    final query = _query.text.trim();
    if (query.isNotEmpty) {
      final results = dataset.search(query);
      return [
        Text(
          results.isEmpty
              ? 'مفيش نتائج لـ«$query» في الكتاب ده.'
              : '${results.length} نتيجة لـ«$query» في الكتاب ده',
          style: SakinaType.caption.copyWith(color: paletteOf(context).muted),
        ),
        const SizedBox(height: SakinaSpacing.sm),
        for (final hadith in results)
          HadithCard(hadith: hadith, onTap: () => widget.onOpenHadith(hadith)),
      ];
    }
    final book = dataset.books.isEmpty ? null : dataset.books.first;
    if (book == null) {
      return [Text('الكتاب فاضي.', style: SakinaType.body)];
    }
    return [
      for (final chapter in book.chapters)
        Padding(
          padding: const EdgeInsets.only(bottom: SakinaSpacing.sm),
          child: SakinaCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              minTileHeight: SakinaSpacing.minTouch,
              title: Text(
                chapter.chapterName ?? 'بدون باب في المصدر',
                style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${chapter.hadiths.length} حديث',
                style: SakinaType.caption.copyWith(
                  color: paletteOf(context).muted,
                ),
              ),
              trailing: Icon(
                Icons.chevron_left,
                color: paletteOf(context).muted,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _ChapterScreen(
                    chapter: chapter,
                    onOpenHadith: widget.onOpenHadith,
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
  }
}

class _ChapterScreen extends StatelessWidget {
  const _ChapterScreen({required this.chapter, required this.onOpenHadith});

  final HadithChapter chapter;
  final void Function(Hadith hadith) onOpenHadith;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          chapter.chapterName ?? 'بدون باب في المصدر',
          style: SakinaType.section,
        ),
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
            for (final hadith in chapter.hadiths)
              HadithCard(hadith: hadith, onTap: () => onOpenHadith(hadith)),
          ],
        ),
      ),
    ),
  );
}

/// The saved hadiths, resolved through the manifest: each id names its book,
/// and only those books are loaded.
class _SavedList extends StatefulWidget {
  const _SavedList({
    required this.library,
    required this.index,
    required this.ids,
    required this.onOpenHadith,
  });

  final BundledHadithLibrary library;
  final HadithIndex index;
  final Set<String> ids;
  final void Function(Hadith hadith) onOpenHadith;

  @override
  State<_SavedList> createState() => _SavedListState();
}

class _SavedListState extends State<_SavedList> {
  List<Hadith>? _hadiths;
  int _missing = 0;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(_SavedList old) {
    super.didUpdateWidget(old);
    if (old.ids.length != widget.ids.length ||
        !old.ids.containsAll(widget.ids)) {
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final byBook = <String, List<String>>{};
    var missing = 0;
    for (final id in widget.ids) {
      final book = widget.index.bookForId(id);
      if (book == null) {
        missing++;
        continue;
      }
      byBook.putIfAbsent(book.id, () => <String>[]).add(id);
    }
    final found = <Hadith>[];
    for (final entry in byBook.entries) {
      try {
        final dataset = await widget.library.openBook(entry.key);
        for (final id in entry.value) {
          final hadith = dataset.byId(id);
          if (hadith == null) {
            missing++;
          } else {
            found.add(hadith);
          }
        }
      } on Object {
        missing += entry.value.length;
      }
    }
    if (!mounted) return;
    setState(() {
      _hadiths = found;
      _missing = missing;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hadiths = _hadiths;
    if (hadiths == null) {
      return const SakinaCard(
        child: Text('بنقرأ المحفوظات…', style: SakinaType.body),
      );
    }
    if (hadiths.isEmpty) {
      return SakinaCard(
        child: Text(
          _missing > 0
              ? 'في $_missing حديث محفوظ مش موجود في البيانات المثبتة.'
              : 'مفيش أحاديث محفوظة لسه. اضغط علامة الحفظ في أي حديث.',
          style: SakinaType.body,
        ),
      );
    }
    return Column(
      children: [
        for (final hadith in hadiths)
          HadithCard(hadith: hadith, onTap: () => widget.onOpenHadith(hadith)),
        if (_missing > 0)
          Text(
            'وفي $_missing حديث محفوظ مش موجود في البيانات المثبتة.',
            style: SakinaType.caption.copyWith(
              color: paletteOf(context).danger,
            ),
          ),
      ],
    );
  }
}
