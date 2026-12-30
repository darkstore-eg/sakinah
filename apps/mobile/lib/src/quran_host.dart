import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_quran/quran.dart';

/// Loads the shipped Quran text once, then hands the section its two
/// screens: the sura index and search, and the mushaf reader.
///
/// The text is a 1.6 MB JSON asset; parsing it takes a few milliseconds, so
/// it is loaded on first entry to the tab rather than at app start.
class QuranHost extends StatefulWidget {
  const QuranHost({super.key, this.pages = const AssetMushafPages()});

  final MushafPageSource pages;

  @override
  State<QuranHost> createState() => _QuranHostState();
}

class _QuranHostState extends State<QuranHost> {
  Future<QuranText>? _text;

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
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _text = _load();
  }

  Future<QuranText> _load() async => QuranText.parse(
    await rootBundle.loadString('packages/sakina_quran/assets/data/quran.json'),
  );

  Future<void> _openPage(QuranText text, int page, {int? surah}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuranReaderScreen(
          text: text,
          pages: widget.pages,
          initialPage: page,
          initialSurah: surah,
          recitation: _recitation,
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
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return QuranIndexScreen(
        text: text,
        onOpenPage: (page) => _openPage(text, page),
      );
    },
  );
}
