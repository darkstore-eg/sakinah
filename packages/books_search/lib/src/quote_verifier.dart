// Quote verifier: is this text in the sources we ship, and where?
//
// The user pastes a text and gets a location, or an honest "not found". There
// is no model and no generation here: a quote is accepted only when every
// content word of it appears in the source and at least 90% of its words appear
// in one unbroken run. One swapped word («صلاة الفرد» for «صلاة الفذ») makes it
// not found, because the app promises the text is quoted as it stands.
//
// The Quran is checked first, from quran.db (Tanzil Uthmani text with sura and
// aya), then the books from core.db. A Quran label is only given when the
// reference is certain: either the verse table says so, or the book itself
// carries the reference right after the quoted words.
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'citation.dart';
import 'engine.dart';

/// Shown when the text is not in the sources we ship. The verifier never
/// guesses and never paraphrases a source.
const String kQuoteNotFound = 'مش لاقي النص ده في المصادر اللي عندنا.';
const String kQuoteTooShort = 'النص قصير جدًا للتحقق منه.';

const double _kMinRun = 0.9;
const int _kCandidates = 20;

final RegExp _quranMark = RegExp(
  r'\[\s*([^\]]{2,40}?)\s*:\s*([0-9\u0660-\u0669]{1,3}(?:\s*[-–]\s*[0-9\u0660-\u0669]{1,3})?)\s*\]',
);
final RegExp _hadithAttr = RegExp(
  r'(رواه\s+[^\n#.،؛»]{2,40}|متفق عليه|أخرجه\s+[^\n#.،؛»]{2,30}|'
  r'عن النبي\s*-?\s*صلى الله عليه وسلم|قال رسول الله\s*-?\s*صلى الله عليه وسلم)',
);

const Set<String> _stop = {
  'من',
  'في',
  'علي',
  'عن',
  'الي',
  'ان',
  'ما',
  'لا',
  'و',
  'او',
  'ثم',
  'قد',
  'هذا',
  'هذه',
  'ذلك',
  'التي',
  'الذي',
};

/// What kind of text the quote turned out to be.
enum QuoteKind {
  /// A verse of the Quran, with its sura and aya.
  quran,

  /// A hadith, with the attribution the book itself states. Never a grade: the
  /// corpus does not carry one, and inventing one in religion is worse than
  /// saying nothing.
  hadith,

  /// A quotation the book carries without saying who said it.
  quoted,

  /// The author's own words.
  scholar,

  /// Not in the sources we ship.
  none,
}

/// One verdict. [label] is the line the screen shows.
class QuoteVerdict {
  const QuoteVerdict({
    required this.found,
    required this.kind,
    required this.label,
    this.book = '',
    this.author = '',
    this.page = '',
    this.sura,
    this.aya,
    this.matched = '',
    this.text = '',
  });

  final bool found;
  final QuoteKind kind;
  final String label;
  final String book;
  final String author;
  final String page;
  final int? sura;
  final int? aya;
  final String matched;
  final String text;

  /// A one-line source under the label, empty when there is nothing to add.
  String get sourceLine {
    switch (kind) {
      case QuoteKind.quran:
        return 'المصحف، نص تنزيل (tanzil.net)';
      case QuoteKind.hadith:
      case QuoteKind.quoted:
      case QuoteKind.scholar:
        return book.isEmpty ? '' : bookWithPlace(book, page, text);
      case QuoteKind.none:
        return '';
    }
  }
}

List<String> _tokens(String text) =>
    normalize(text).split(' ').where((t) => t.isNotEmpty).toList();

List<String> _content(List<String> tokens) =>
    tokens.where((t) => !_stop.contains(t)).toList();

(int, int) _lcsRun(List<String> a, List<String> b) {
  if (a.isEmpty || b.isEmpty) return (0, 0);
  var bestLen = 0;
  var bestStart = 0;
  var prev = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    for (var j = 1; j <= b.length; j++) {
      if (a[i - 1] == b[j - 1]) {
        cur[j] = prev[j - 1] + 1;
        if (cur[j] > bestLen) {
          bestLen = cur[j];
          bestStart = j - cur[j];
        }
      }
    }
    prev = cur;
  }
  return (bestLen, bestStart);
}

(double, String) _match(List<String> quoteTokens, List<String> sourceTokens) {
  if (sourceTokens.isEmpty || quoteTokens.isEmpty) return (0.0, '');
  final (len, start) = _lcsRun(quoteTokens, sourceTokens);
  return (
    len / quoteTokens.length,
    sourceTokens.sublist(start, start + len).join(' '),
  );
}

/// Uthmani spelling and typed spelling differ mostly in the alef
/// («إِلَٰه» / «إله», «ٱلزِّنَىٰ» / «الزنى»). Dropping it from words longer than
/// two letters makes the two meet without touching any other letter.
String quranNormalize(String text) {
  var out = text
      .replaceAll('\u0670', 'ا')
      .replaceAll('\u0671', 'ا')
      .replaceAll('\u0653', '')
      .replaceAll('\u0654', '')
      .replaceAll('\u0655', '')
      .replaceAll('\u06e1', '')
      .replaceAll('\u06e2', '')
      .replaceAll('\u06df', '')
      .replaceAll('\u06e5', '')
      .replaceAll('\u06e6', '');
  out = normalize(out);
  return out
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w.length > 2 ? w.replaceAll('ا', '') : w)
      .join(' ');
}

List<String> _qtokens(String text) =>
    quranNormalize(text).split(' ').where((t) => t.isNotEmpty).toList();

String _shortAuthor(String author) {
  final parts = author
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  return parts.take(3).join(' ');
}

String _cleanAttr(String raw) {
  var text = raw.replaceAll(RegExp(r'["«»]'), ' ');
  text = text.split(RegExp(r'[#،؛:]')).first;
  final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  return words.take(6).join(' ');
}

String _context(String passage, String matched) {
  if (matched.isEmpty) return passage;
  final idx = passage.indexOf(matched.split(' ').first);
  if (idx < 0) return passage;
  final from = idx - 120 < 0 ? 0 : idx - 120;
  final to = idx + matched.length + 200;
  return passage.substring(from, to > passage.length ? passage.length : to);
}

QuoteVerdict _label(
  String book,
  String author,
  String page,
  String passage,
  String matched,
) {
  final ctx = _context(passage, matched);
  final first = matched.split(' ').first;
  final at = first.isEmpty ? -1 : ctx.indexOf(first);
  final window = at >= 0
      ? ctx.substring(
          at,
          at + matched.length + 100 > ctx.length
              ? ctx.length
              : at + matched.length + 100,
        )
      : ctx;
  final quran = _quranMark.firstMatch(window);
  if (quran != null && ctx.contains('{')) {
    return QuoteVerdict(
      found: true,
      kind: QuoteKind.quran,
      label:
          'قرآن — سورة ${quran.group(1)!.trim()}، الآية ${quran.group(2)!.trim()}',
      book: book,
      page: page,
      matched: matched,
      text: passage,
    );
  }
  final quoted =
      passage.contains('«') ||
      passage.contains('"') ||
      passage.contains('\u201d') ||
      (passage.contains('(') && passage.contains(')')) ||
      passage.contains('{');
  final attr = _hadithAttr.firstMatch(ctx) ?? _hadithAttr.firstMatch(passage);
  if (attr != null && quoted) {
    final attribution = _cleanAttr(attr.group(1)!);
    return QuoteVerdict(
      found: true,
      kind: QuoteKind.hadith,
      label: 'حديث — $attribution — ${bookWithPlace(book, page, passage)}',
      book: book,
      author: author,
      page: page,
      matched: matched,
      text: passage,
    );
  }
  if (quoted) {
    return QuoteVerdict(
      found: true,
      kind: QuoteKind.quoted,
      label: 'نص منقول في ${bookWithPlace(book, page, passage)}',
      book: book,
      author: author,
      page: page,
      matched: matched,
      text: passage,
    );
  }
  final who = author.isEmpty ? '' : ' (${_shortAuthor(author)})';
  return QuoteVerdict(
    found: true,
    kind: QuoteKind.scholar,
    label: 'كلام عالم — ${bookWithPlace(book, page, passage)}$who',
    book: book,
    author: author,
    page: page,
    matched: matched,
    text: passage,
  );
}

/// The verifier itself: two read-only SQLite files, no network, no model.
final class QuoteVerifier {
  QuoteVerifier({required String booksPath, String? quranPath})
    : _books = sqlite3.open(booksPath, mode: OpenMode.readOnly),
      _quran = quranPath != null && File(quranPath).existsSync()
          ? sqlite3.open(quranPath, mode: OpenMode.readOnly)
          : null;

  final Database _books;
  final Database? _quran;

  /// Whether Quran verses can be named with their sura and aya.
  bool get hasQuran => _quran != null;

  /// Looks one pasted text up.
  QuoteVerdict check(String quote) {
    final text = quote.trim();
    final tokens = _tokens(text);
    if (tokens.length < 3) {
      return const QuoteVerdict(
        found: false,
        kind: QuoteKind.none,
        label: kQuoteTooShort,
      );
    }
    final verse = _checkQuran(text, tokens);
    if (verse != null) return verse;
    return _checkBooks(text, tokens);
  }

  QuoteVerdict? _checkQuran(String quote, List<String> tokens) {
    final db = _quran;
    if (db == null) return null;
    final qtoks = _qtokens(quote);
    if (qtoks.length < 3) return null;
    final content = _content(qtoks);
    final terms = queryTerms(quote);
    if (terms.isEmpty) return null;
    final expr = terms.map((t) => '"$t"').join(' OR ');
    final rows = db.select(
      'select a.id, a.sura, a.aya, a.text, s.name from ayah_fts f '
      'join ayah a on a.id = f.rowid join sura s on s.num = a.sura '
      'where ayah_fts match ? order by bm25(ayah_fts) limit ?',
      [expr, _kCandidates],
    );
    final variants = <List<Object>>[];
    for (final row in rows) {
      variants.add([
        row['sura'] as int,
        row['aya'] as int,
        row['text'] as String,
        row['name'] as String,
      ]);
      // A quote may run over a verse boundary.
      final next = db.select('select aya, text from ayah where id = ?', [
        (row['id'] as int) + 1,
      ]);
      if (next.isNotEmpty) {
        variants.add([
          row['sura'] as int,
          row['aya'] as int,
          '${row['text']} ${next.first['text']}',
          row['name'] as String,
        ]);
      }
    }
    double bestRatio = 0;
    Map<String, Object>? best;
    var bestMatched = '';
    for (final v in variants) {
      final verseText = v[2] as String;
      final ptoks = _qtokens(verseText);
      final (ratio, matched) = _match(qtoks, ptoks);
      if (ratio <= 0) continue;
      final pool = ptoks.toSet();
      if (content.any((w) => !pool.contains(w))) continue;
      if (ratio >= _kMinRun && ratio > bestRatio) {
        bestRatio = ratio;
        bestMatched = matched;
        best = {
          'sura': v[0] as int,
          'aya': v[1] as int,
          'name': v[3] as String,
          'text': verseText,
        };
      }
    }
    if (best == null) return null;
    return QuoteVerdict(
      found: true,
      kind: QuoteKind.quran,
      label: 'قرآن — سورة ${best['name']}، الآية ${best['aya']}',
      sura: best['sura'] as int,
      aya: best['aya'] as int,
      matched: bestMatched,
      text: best['text'] as String,
    );
  }

  QuoteVerdict _checkBooks(String quote, List<String> tokens) {
    final content = _content(tokens);
    final terms = queryTerms(quote);
    if (terms.isEmpty) {
      return const QuoteVerdict(
        found: false,
        kind: QuoteKind.none,
        label: kQuoteTooShort,
      );
    }
    final expr = terms.map((t) => '"$t"').join(' OR ');
    final rows = _books.select(
      'select p.id, p.book, p.author, p.page, p.text from f '
      'join p on p.id = f.rowid where f match ? order by bm25(f) limit ?',
      [expr, _kCandidates],
    );
    final variants = <List<String>>[];
    for (final row in rows) {
      final book = (row['book'] as String?) ?? '';
      final author = (row['author'] as String?) ?? '';
      final page = (row['page'] as String?) ?? '';
      final text = (row['text'] as String?) ?? '';
      variants.add([book, author, page, text]);
      // A quote that straddles two index chunks is looked for in both.
      final next = _books.select('select text from p where id = ?', [
        (row['id'] as int) + 1,
      ]);
      if (next.isNotEmpty) {
        variants.add([book, author, page, '$text ${next.first['text']}']);
      }
    }
    double bestRatio = 0;
    List<String>? best;
    var bestMatched = '';
    for (final v in variants) {
      final ptoks = _tokens(v[3]);
      final (ratio, matched) = _match(tokens, ptoks);
      if (ratio <= 0) continue;
      final pool = ptoks.toSet();
      if (content.any((w) => !pool.contains(w))) continue;
      if (ratio >= _kMinRun && ratio > bestRatio) {
        bestRatio = ratio;
        bestMatched = matched;
        best = v;
      }
    }
    if (best == null) {
      return const QuoteVerdict(
        found: false,
        kind: QuoteKind.none,
        label: kQuoteNotFound,
      );
    }
    final rawPage = best[2];
    final trimmed = rawPage.replaceFirst(RegExp(r'^0+'), '');
    return _label(
      best[0],
      best[1],
      trimmed.isEmpty ? rawPage : trimmed,
      best[3],
      bestMatched,
    );
  }

  void close() {
    _books.dispose();
    _quran?.dispose();
  }
}
