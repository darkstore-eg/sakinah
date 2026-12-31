import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'catalogue.dart';
import 'downloads.dart';
import 'model.dart';
import 'player.dart';

/// «تلاوات القرآن»: eight reciters, all 114 suras each.
///
/// Listening streams from the network by default; a sura can be downloaded
/// and then plays from the device with no connection. Nothing is bundled in
/// the app: the audio is either a stream or a file the reader asked for.
class RecitationsScreen extends StatefulWidget {
  const RecitationsScreen({
    super.key,
    required this.catalogue,
    required this.downloads,
    required this.player,
  });

  final RecitationCatalogue catalogue;
  final RecitationDownloads downloads;
  final RecitationAudioPlayer player;

  @override
  State<RecitationsScreen> createState() => _RecitationsScreenState();
}

class _RecitationsScreenState extends State<RecitationsScreen> {
  late final RecitationPlayerController _controller =
      RecitationPlayerController(
        catalogue: widget.catalogue,
        player: widget.player,
        downloads: widget.downloads,
        reciter: kReciters.first,
      );

  @override
  void initState() {
    super.initState();
    widget.downloads.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openSource() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RecitationsSourceScreen()),
    );
  }

  void _openReciter(Reciter reciter) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReciterSurahsScreen(
          reciter: reciter,
          catalogue: widget.catalogue,
          downloads: widget.downloads,
          controller: _controller,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('تلاوات القرآن'),
        actions: [
          IconButton(
            tooltip: 'مصدر التلاوات',
            onPressed: _openSource,
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.downloads,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.only(bottom: SakinaSpacing.lg),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  SakinaSpacing.page,
                  SakinaSpacing.sm,
                  SakinaSpacing.page,
                  SakinaSpacing.sm,
                ),
                child: Text(
                  'اسمع من الإنترنت، أو نزّل السورة على جهازك وتشتغل من غير نت.',
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
              ),
              for (final reciter in kReciters)
                _ReciterTile(
                  reciter: reciter,
                  downloaded: widget.downloads.downloadedFor(
                    reciter.recitationCode,
                  ),
                  onTap: () => _openReciter(reciter),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  SakinaSpacing.page,
                  SakinaSpacing.lg,
                  SakinaSpacing.page,
                  SakinaSpacing.lg,
                ),
                child: Text(
                  'التلاوات من mp3quran.net، ومفيش أي تسجيل جوه التطبيق: '
                  'الصوت بيتحمّل عند الطلب أو بيتنزّل على جهازك.',
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _PlayerBar(controller: _controller),
    );
  }
}

class _ReciterTile extends StatelessWidget {
  const _ReciterTile({
    required this.reciter,
    required this.downloaded,
    required this.onTap,
  });

  final Reciter reciter;
  final int downloaded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListTile(
      minTileHeight: SakinaSpacing.minTouch,
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: palette.mint, shape: BoxShape.circle),
        child: Icon(Icons.headphones, size: 20, color: palette.deepGreen),
      ),
      title: Text(
        reciter.nameAr,
        style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${reciter.styleAr} • حفص عن عاصم • ${reciter.surahCount} سورة'
        '${downloaded > 0 ? ' • منزّل $downloaded' : ''}',
        style: SakinaType.caption.copyWith(color: palette.muted),
      ),
      trailing: Icon(Icons.chevron_left, color: palette.muted),
    );
  }
}

/// The 114 suras of one reciter, with a download control on every row and
/// the player along the bottom.
class ReciterSurahsScreen extends StatefulWidget {
  const ReciterSurahsScreen({
    super.key,
    required this.reciter,
    required this.catalogue,
    required this.downloads,
    required this.controller,
  });

  final Reciter reciter;
  final RecitationCatalogue catalogue;
  final RecitationDownloads downloads;
  final RecitationPlayerController controller;

  @override
  State<ReciterSurahsScreen> createState() => _ReciterSurahsScreenState();
}

class _ReciterSurahsScreenState extends State<ReciterSurahsScreen> {
  List<SurahAudio>? _audio;

  /// Sizes already asked for, by sura. A null value is a host that did not
  /// say, which is a fact too: it is not asked again.
  final Map<int, int?> _sizes = <int, int?>{};
  final Set<int> _pending = <int>{};

  @override
  void initState() {
    super.initState();
    _loadAudio();
  }

  Future<void> _loadAudio() async {
    try {
      final audio = await widget.catalogue.surahs(
        widget.reciter.recitationCode,
      );
      if (!mounted) return;
      setState(() => _audio = audio);
    } on Object {
      // No catalogue: the list still opens, and a tap on a sura that is not
      // downloaded says so in the player instead of failing silently.
      if (mounted) setState(() => _audio = const <SurahAudio>[]);
    }
  }

  SurahAudio? _audioFor(int surah) {
    for (final entry in _audio ?? const <SurahAudio>[]) {
      if (entry.surah == surah) return entry;
    }
    return null;
  }

  void _requestSize(int surah) {
    if (_sizes.containsKey(surah) || _pending.contains(surah)) return;
    final audio = _audioFor(surah);
    if (audio == null) return;
    _pending.add(surah);
    widget.catalogue.sizeOf(audio.url).then((bytes) {
      if (!mounted) return;
      setState(() {
        _pending.remove(surah);
        _sizes[surah] = bytes;
      });
    });
  }

  Future<void> _download(int surah) async {
    final audio = _audioFor(surah);
    var bytes = _sizes[surah];
    if (bytes == null && audio != null) {
      bytes = await widget.catalogue.sizeOf(audio.url);
      if (!mounted) return;
      setState(() => _sizes[surah] = bytes);
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('تنزيل ${surahLabel(surah)}'),
        content: Text(
          bytes == null
              ? 'حجم الملف مش معروف دلوقتي. التنزيل هيمشي على بياناتك، '
                    'وتقدر تمسحه في أي وقت.'
              : 'حجم الملف ${formatBytes(bytes)}. التنزيل هيمشي على بياناتك، '
                    'وتقدر تمسحه في أي وقت.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('تنزيل'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.downloads.download(widget.reciter, surah);
    final error = widget.downloads.errorFor(
      widget.reciter.recitationCode,
      surah,
    );
    if (error != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _delete(int surah) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('مسح ${surahLabel(surah)}'),
        content: const Text(
          'السورة هتتشال من جهازك، ولو عايز تسمعها تاني هتحتاج تنزلها أو '
          'تسمعها من الإنترنت.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.downloads.delete(widget.reciter.recitationCode, surah);
    }
  }

  Future<void> _deleteAll() async {
    final count = widget.downloads.count;
    if (count == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('مسح كل التنزيلات'),
        content: Text(
          'هيتشال $count سورة بمساحة '
          '${formatBytes(widget.downloads.totalBytes)} من جهازك.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('امسح الكل'),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.downloads.deleteAll();
  }

  Future<void> _play(int surah) async {
    await widget.controller.open(widget.reciter, surah);
    final error = widget.controller.message;
    if (error != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.reciter.nameAr),
        actions: [
          ListenableBuilder(
            listenable: widget.downloads,
            builder: (context, _) => PopupMenuButton<void>(
              tooltip: 'التنزيلات',
              itemBuilder: (context) => [
                PopupMenuItem<void>(
                  enabled: widget.downloads.count > 0,
                  onTap: _deleteAll,
                  child: Text(
                    widget.downloads.count == 0
                        ? 'مفيش تنزيلات'
                        : 'مسح كل التنزيلات '
                              '(${formatBytes(widget.downloads.totalBytes)})',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([widget.downloads, widget.controller]),
          builder: (context, _) => ListView.builder(
            padding: const EdgeInsets.only(bottom: SakinaSpacing.lg),
            itemCount: 115,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    SakinaSpacing.page,
                    SakinaSpacing.sm,
                    SakinaSpacing.page,
                    SakinaSpacing.xs,
                  ),
                  child: Text(
                    'اضغط على السورة تسمعها من الإنترنت. نزّلها لو عايز '
                    'تسمعها من غير نت.',
                    style: SakinaType.caption.copyWith(color: palette.muted),
                  ),
                );
              }
              final surah = index;
              final downloaded = widget.downloads.isDownloaded(
                widget.reciter.recitationCode,
                surah,
              );
              final playing =
                  widget.controller.surah == surah &&
                  widget.controller.reciter?.code == widget.reciter.code;
              return _SurahTile(
                surah: surah,
                audio: _audioFor(surah),
                size: _sizes[surah],
                sizePending: _pending.contains(surah),
                downloadedBytes: downloaded
                    ? widget.downloads.bytesFor(
                        widget.reciter.recitationCode,
                        surah,
                      )
                    : null,
                progress: widget.downloads.progressFor(
                  widget.reciter.recitationCode,
                  surah,
                ),
                playing: playing,
                onTap: () => _play(surah),
                onDownload: () => _download(surah),
                onCancel: () => widget.downloads.cancel(
                  widget.reciter.recitationCode,
                  surah,
                ),
                onDelete: () => _delete(surah),
                onSizeNeeded: () => _requestSize(surah),
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: _PlayerBar(controller: widget.controller),
    );
  }
}

class _SurahTile extends StatefulWidget {
  const _SurahTile({
    required this.surah,
    required this.audio,
    required this.size,
    required this.sizePending,
    required this.downloadedBytes,
    required this.progress,
    required this.playing,
    required this.onTap,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
    required this.onSizeNeeded,
  });

  final int surah;
  final SurahAudio? audio;
  final int? size;
  final bool sizePending;
  final int? downloadedBytes;
  final double? progress;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onDelete;
  final VoidCallback onSizeNeeded;

  @override
  State<_SurahTile> createState() => _SurahTileState();
}

class _SurahTileState extends State<_SurahTile> {
  @override
  void initState() {
    super.initState();
    _askForSize();
  }

  @override
  void didUpdateWidget(covariant _SurahTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio == null && widget.audio != null) _askForSize();
  }

  /// The size is what the reader weighs before downloading, so the rows the
  /// list actually builds ask for it; the catalogue caches the answer.
  void _askForSize() {
    if (widget.downloadedBytes != null) return;
    if (widget.size != null || widget.sizePending) return;
    if (widget.audio == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSizeNeeded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final audio = widget.audio;
    final details = <String>[
      if (audio != null && audio.duration > Duration.zero)
        formatPlayback(audio.duration),
      if (widget.downloadedBytes case final bytes?)
        'منزّلة • ${formatBytes(bytes)}'
      else if (widget.size case final bytes?)
        formatBytes(bytes)
      else
        'الحجم…',
    ];
    final progress = widget.progress;
    return ListTile(
      minTileHeight: SakinaSpacing.minTouch,
      onTap: widget.onTap,
      selected: widget.playing,
      selectedTileColor: palette.mintSurface,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.playing ? palette.deepGreen : palette.mint,
          shape: BoxShape.circle,
        ),
        child: widget.playing
            ? Icon(Icons.graphic_eq, size: 20, color: palette.onDeepGreen)
            : Text('${widget.surah}', style: SakinaType.caption),
      ),
      title: Text(
        surahLabel(widget.surah),
        style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        details.join(' • '),
        style: SakinaType.caption.copyWith(color: palette.muted),
      ),
      trailing: progress != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    value: progress > 0 ? progress : null,
                    strokeWidth: 2.5,
                  ),
                ),
                IconButton(
                  tooltip: 'إلغاء التنزيل',
                  onPressed: widget.onCancel,
                  icon: const Icon(Icons.close),
                ),
              ],
            )
          : widget.downloadedBytes != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.download_done, color: palette.green),
                IconButton(
                  tooltip: 'امسح التنزيل',
                  onPressed: widget.onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            )
          : IconButton(
              tooltip: 'تنزيل',
              onPressed: widget.onDownload,
              icon: const Icon(Icons.download_outlined),
            ),
    );
  }
}

/// The player: what is playing, where it comes from, and the transport.
class _PlayerBar extends StatelessWidget {
  const _PlayerBar({required this.controller});

  final RecitationPlayerController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final surah = controller.surah;
      if (surah == null) return const SizedBox.shrink();
      final palette = context.palette;
      final message = controller.message;
      final duration = controller.duration;
      final total = duration?.inMilliseconds ?? 0;
      final position = controller.position.inMilliseconds.clamp(0, total);
      return Material(
        color: palette.card,
        elevation: 8,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              SakinaSpacing.md,
              SakinaSpacing.sm,
              SakinaSpacing.md,
              SakinaSpacing.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            surahLabel(surah),
                            style: SakinaType.body.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            message ??
                                (controller.isBusy
                                    ? 'بنجهّز التلاوة…'
                                    : controller.fromFile
                                    ? 'من الملف المنزّل'
                                    : 'بثّ من الإنترنت'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: SakinaType.caption.copyWith(
                              color:
                                  message != null &&
                                      controller.status ==
                                          RecitationPlayback.error
                                  ? palette.danger
                                  : palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: controller.isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
                      onPressed: controller.isBusy ? null : controller.toggle,
                      icon: Icon(
                        controller.isPlaying
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_filled,
                        size: 40,
                        color: palette.deepGreen,
                      ),
                    ),
                    IconButton(
                      tooltip: 'السورة اللي بعدها',
                      onPressed: surah >= 114 ? null : controller.next,
                      icon: Icon(Icons.skip_next, color: palette.deepGreen),
                    ),
                  ],
                ),
                if (total > 0) ...[
                  Slider(
                    value: position.toDouble(),
                    max: total.toDouble(),
                    onChanged: (value) =>
                        controller.seek(Duration(milliseconds: value.round())),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SakinaSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Text(
                          formatPlayback(controller.position),
                          style: SakinaType.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          formatPlayback(duration ?? Duration.zero),
                          style: SakinaType.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Where the audio comes from: the source, the licence and the catalogue
/// this section reads.
class RecitationsSourceScreen extends StatelessWidget {
  const RecitationsSourceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('مصدر التلاوات')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(SakinaSpacing.page),
          children: [
            const SectionTitle('المصدر'),
            SakinaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'mp3quran.net',
                    style: SakinaType.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: SakinaSpacing.xs),
                  Text(
                    'كل التلاوات هنا من موقع mp3quran.net، بيتقرأ من واجهته '
                    'العامة (api.mp3quran.net/v4) اللي مش محتاجة مفتاح. '
                    'الموقع بيقول إن الصوت متاح للاستخدام المجاني؛ ولو '
                    'السياسة دي اتغيرت، التطبيق بيقف عند حد إنه يبثّ من '
                    'سيرفراتهم أو ينزّل منها بس.',
                    style: SakinaType.caption.copyWith(color: palette.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.lg),
            const SectionTitle('القراء'),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
              child: Column(
                children: [
                  for (final reciter in kReciters)
                    ListTile(
                      dense: true,
                      title: Text(reciter.nameAr, style: SakinaType.body),
                      subtitle: Text(
                        '${reciter.styleAr} • حفص عن عاصم • '
                        '${reciter.surahCount} سورة',
                        style: SakinaType.caption.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.lg),
            const SectionTitle('التنزيل والمساحة'),
            SakinaCard(
              child: Text(
                'مفيش أي تلاوة جوه التطبيق. السماع من الإنترنت هو الأصل، '
                'والتنزيل اختياري: الملف بيتخزن على جهازك بس، ومش بيتشحن '
                'مع التطبيق ولا بيتبعت لأي حد. تقدر تمسح أي سورة أو تمسح '
                'كل التنزيلات من نفس الشاشة.',
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
