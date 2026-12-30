import 'arabic_text.dart';
import 'hadith.dart';

/// Offline search over the bundled records.
///
/// Matching is on normalised text, so diacritics and hamza forms do not
/// matter to the reader. A record matches when every query token appears
/// somewhere in its text, narrator, book, chapter or number. Results keep
/// the dataset's order; nothing is reordered by an invented relevance score.
final class HadithSearchIndex {
  HadithSearchIndex(List<Hadith> hadiths)
    : _haystacks = [
        for (final hadith in hadiths)
          normalizeArabic(
            [
              hadith.arabicText,
              hadith.narrator ?? '',
              hadith.bookName,
              hadith.chapterName ?? '',
              hadith.hadithNumber ?? '',
            ].join(' '),
          ),
      ],
      _hadiths = List<Hadith>.unmodifiable(hadiths);

  final List<Hadith> _hadiths;
  final List<String> _haystacks;

  List<Hadith> search(String query) {
    final tokens = searchTokens(query);
    if (tokens.isEmpty) return const <Hadith>[];
    final results = <Hadith>[];
    for (var i = 0; i < _hadiths.length; i++) {
      final haystack = _haystacks[i];
      var matches = true;
      for (final token in tokens) {
        if (!haystack.contains(token)) {
          matches = false;
          break;
        }
      }
      if (matches) results.add(_hadiths[i]);
    }
    return results;
  }
}
