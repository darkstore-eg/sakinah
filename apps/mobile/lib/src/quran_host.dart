import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_quran/quran.dart';

import 'recitations_host.dart';

/// Loads the shipped Quran text once, then hands the section its screens:
/// the sura index and search, and the mushaf reader.
///
/// The text is a 1.6 MB JSON asset; parsing it takes a few milliseconds, so
/// it is loaded on first entry to the tab rather than at app start.
class QuranHost extends StatefulWidget {
  const QuranHost({
    super.key,
    this.pages = const AssetMushafPages(),
    this.savedStore,
    this.lastPage,
    this.onPageChanged,
    this.onTafsir,
  });

  final MushafPageSource pages;

  /// Where the saved ayat live. Null is a build with nowhere to keep them:
  /// the reader then offers no save button instead of one that forgets.
  final SavedAyahStore? savedStore;

  /// The page the reader stopped on last time, or null on a first run. The
  /// index shows it as «كمّل قراءتك».
  final int? lastPage;

  /// Every page the reader lands on, so the app can remember the position.
  final void Function(int page, int surah)? onPageChanged;

  /// Opens the tafsir of an ayah, with its sura name. Null leaves the
  /// reader without a tafsir button.
  final void Function(Ayah ayah, String suraName)? onTafsir;

  @override
  State<QuranHost> createState() => _QuranHostState();
}

class _QuranHostState extends State<QuranHost> {
  Future<QuranText>? _text;

  /// The saved list, created once the text is parsed: resolving a stored
  /// reference needs the text, so the two are built together.
  SavedAyat? _saved;

  /// One recitation controller for the section: the player lives as long as
  /// the tab does, and the reader stops it when it is left.
  late final RecitationController _recitation = RecitationController(
    client: HttpMp3QuranClient(),
    player: JustAudioRecitationPlayer(),
    reciter: HttpMp3QuranClient.shipped.first,
  );

  @override
  void dispose() {
    _recitation.dispose();
    _saved?.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _text = _load();
  }

  Future<QuranText> _load() async {
    final text = QuranText.parse(
      await rootBundle.loadString(
        'packages/sakina_quran/assets/data/quran.json',
      ),
    );
    final store = widget.savedStore;
    if (store != null) {
      final saved = SavedAyat(store: store, text: text);
      await saved.load();
      _saved = saved;
    }
    return text;
  }

  /// The recitations section: eight reciters, streamed or downloaded sura by
  /// sura. Built on first open, never at app start.
  void _openRecitations() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const RecitationsHost()));
  }

  Future<void> _openPage(QuranText text, int page, {int? surah}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuranReaderScreen(
          text: text,
          pages: widget.pages,
          initialPage: page,
          initialSurah: surah,
          recitation: _recitation,
          saved: _saved,
          onTafsir: widget.onTafsir,
          onPageChanged: widget.onPageChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<QuranText>(
    future: _text,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          appBar: AppBar(title: const Text('القرآن الكريم')),
          body: Padding(
            padding: const EdgeInsets.all(SakinaSpacing.page),
            child: Text(
              'تعذّر تحميل نص المصحف من التطبيق. '
              'جرّب إعادة فتح التطبيق.',
              style: SakinaType.body,
            ),
          ),
        );
      }
      final text = snapshot.data;
      if (text == null) {
        // A still line, not a spinner: a spinner never lets a widget test
        // settle, and this wait is a couple of frames anyway.
        return const Scaffold(
          body: Center(child: Text('بنفتح المصحف…', style: SakinaType.body)),
        );
      }
      return QuranIndexScreen(
        text: text,
        saved: _saved,
        lastPage: widget.lastPage,
        onOpenPage: (page, {int? sura}) => _openPage(text, page, surah: sura),
        onOpenRecitations: _openRecitations,
      );
    },
  );
}
