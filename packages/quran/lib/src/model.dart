import 'dart:convert';

/// Number of text lines on one mushaf page. The KFGQPC data numbers every
/// ayah's first and last line inside this 15-line grid.
const int linesPerPage = 15;

/// One sura of the mushaf.
class Surah {
  const Surah({
    required this.number,
    required this.nameAr,
    required this.nameEn,
    required this.ayahCount,
    required this.firstPage,
    required this.juz,
  });

  final int number;
  final String nameAr;
  final String nameEn;
  final int ayahCount;

  /// The mushaf page the sura starts on.
  final int firstPage;

  /// The juz the sura starts in.
  final int juz;
}

/// One ayah, with the position it occupies on the page.
class Ayah {
  const Ayah({
    required this.sura,
    required this.number,
    required this.page,
    required this.firstLine,
    required this.lastLine,
    required this.text,
  });

  final int sura;
  final int number;
  final int page;

  /// First and last line of [page] the ayah covers (1..[linesPerPage]).
  final int firstLine;
  final int lastLine;

  /// The approved Hafs text, Uthmani orthography, with the ayah-number
  /// ornament at the end.
  final String text;

  /// `2:255` style reference.
  String get reference => '$sura:$number';
}

/// One search result: the ayah plus where the match sits in it.
class SearchHit {
  const SearchHit({required this.ayah, required this.matchStart});
  final Ayah ayah;

  /// Index into [Ayah.text] where the (normalised) match begins, for
  /// highlighting. Approximate by construction: matching runs on the
  /// normalised text, whose length differs from the original.
  final int matchStart;
}

/// Where the shipped text came from. Rendered in the app's credit.
class QuranSource {
  const QuranSource({
    required this.edition,
    required this.publisher,
    required this.url,
    required this.sha256,
    required this.ayahCount,
    required this.suraCount,
    required this.pageCount,
  });

  final String edition;
  final String publisher;
  final String url;
  final String sha256;
  final int ayahCount;
  final int suraCount;
  final int pageCount;
}

/// The whole Quran text, parsed once and held in memory.
///
/// Parsing the shipped 1.6 MB file takes a few milliseconds; the reader and
/// the search both run off this one object.
class QuranText {
  QuranText._(this.source, this.suras, this.ayat, this.lineCenters)
    : _byPage = {},
      _bySura = {},
      _byRef = {} {
    for (final ayah in ayat) {
      (_byPage[ayah.page] ??= <Ayah>[]).add(ayah);
      (_bySura[ayah.sura] ??= <Ayah>[]).add(ayah);
      _byRef[ayah.reference] = ayah;
    }
  }

  /// Parse the JSON asset. Throws [FormatException] when the payload is not
  /// the shape this section ships.
  factory QuranText.parse(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Quran data must be a JSON object');
    }
    final sourceJson = decoded['source'];
    final linesJson = decoded['lines'];
    final surasJson = decoded['suras'];
    final ayatJson = decoded['ayat'];
    if (sourceJson is! Map<String, dynamic> ||
        surasJson is! List ||
        ayatJson is! List) {
      throw const FormatException('Quran data is missing source/suras/ayat');
    }
    final suras = <Surah>[
      for (final item in surasJson)
        Surah(
          number: (item as Map<String, dynamic>)['n'] as int,
          nameAr: item['ar'] as String,
          nameEn: item['en'] as String,
          ayahCount: item['ayat'] as int,
          firstPage: item['page'] as int,
          juz: item['juz'] as int,
        ),
    ];
    final ayat = <Ayah>[
      for (final item in ayatJson)
        Ayah(
          sura: (item as Map<String, dynamic>)['s'] as int,
          number: item['a'] as int,
          page: item['p'] as int,
          firstLine: item['l'] as int,
          lastLine: item['e'] as int,
          text: item['t'] as String,
        ),
    ];
    final lineCenters = <List<int>>[
      if (linesJson is List)
        for (final page in linesJson) [for (final y in page as List) y as int],
    ];
    return QuranText._(
      QuranSource(
        edition: sourceJson['edition'] as String,
        publisher: sourceJson['publisher'] as String,
        url: sourceJson['url'] as String,
        sha256: sourceJson['sha256'] as String,
        ayahCount: sourceJson['ayat'] as int,
        suraCount: sourceJson['suras'] as int,
        pageCount: sourceJson['pages'] as int,
      ),
      suras,
      ayat,
      lineCenters,
    );
  }

  final QuranSource source;
  final List<Surah> suras;
  final List<Ayah> ayat;

  /// For each page, the y of each of the [linesPerPage] text lines in the
  /// shipped 1440 x 2083 page image, measured from the page's own ink.
  final List<List<int>> lineCenters;
  final Map<int, List<Ayah>> _byPage;
  final Map<int, List<Ayah>> _bySura;

  /// Every ayah by its `sura:number` reference, for the saved list.
  final Map<String, Ayah> _byRef;

  /// Sura 1..114, or null when out of range.
  Surah? surah(int number) =>
      number >= 1 && number <= suras.length ? suras[number - 1] : null;

  /// Every ayah on [page], in mushaf order.
  List<Ayah> ayatOnPage(int page) => _byPage[page] ?? const <Ayah>[];

  /// The sura that *begins* on [page], or null when the page starts inside a
  /// sura. Most sura openings share their page with the end of the previous
  /// one (al-Kahf begins on the page that still holds al-Isra 105-111), so
  /// "the sura of the first ayah on the page" is the wrong answer for them.
  Surah? surahStartingOnPage(int page) {
    for (final sura in suras) {
      if (sura.firstPage == page) return sura;
    }
    return null;
  }

  /// The sura to play for [page]: the one that begins there when one does,
  /// otherwise the sura of the page's first ayah.
  int surahAtPage(int page) {
    final starting = surahStartingOnPage(page);
    if (starting != null) return starting.number;
    final ayat = ayatOnPage(page);
    return ayat.isEmpty ? 1 : ayat.first.sura;
  }

  /// Every ayah of sura [sura], in order.
  List<Ayah> ayatOfSura(int sura) => _bySura[sura] ?? const <Ayah>[];

  /// The ayah at [sura]:[number], or null when the reference is not in the
  /// shipped text.
  Ayah? ayahAt(int sura, int number) => _byRef['$sura:$number'];

  /// The ayat that cover [line] of [page]. A line usually holds the tail of
  /// one ayah and the head of the next, so this is a list.
  List<Ayah> ayatAtLine(int page, int line) => [
    for (final ayah in ayatOnPage(page))
      if (line >= ayah.firstLine && line <= ayah.lastLine) ayah,
  ];

  /// The page [page], clamped to the mushaf.
  int clampPage(int page) => page < 1 ? 1 : (page > 604 ? 604 : page);

  /// The text line of [page] that a vertical position falls on.
  ///
  /// [y] is in pixels of the shipped page image ([pageHeight] tall). The
  /// printed grid is not height/15: the measured line pitch is ~115 px on a
  /// 2083 px page, and the two opening pages use a smaller centred layout,
  /// which is why the centres ship with the data instead of being derived.
  int lineAt(int page, double y, {double pageHeight = 2083}) {
    if (lineCenters.isEmpty) {
      return ((y / pageHeight) * linesPerPage).floor().clamp(1, linesPerPage);
    }
    final centers = lineCenters[clampPage(page) - 1];
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < centers.length; i++) {
      final distance = (centers[i] - y).abs().toDouble();
      if (distance < bestDistance) {
        bestDistance = distance;
        best = i;
      }
    }
    return best + 1;
  }

  /// Whole-Quran search over the approved text.
  ///
  /// The layout pages carry no text layer, so this is the only way the
  /// mushaf becomes searchable. Matching ignores the diacritics, the
  /// tatweel, the ayah-number ornaments and the alef/ya/ta-marbuta spelling
  /// variants, so a reader can type ordinary Arabic.
  List<SearchHit> search(String query, {int limit = 100}) {
    final needle = normalizeArabic(query);
    if (needle.isEmpty) return const [];
    final hits = <SearchHit>[];
    for (final ayah in ayat) {
      final haystack = normalizeArabic(ayah.text);
      final index = haystack.indexOf(needle);
      if (index >= 0) {
        hits.add(SearchHit(ayah: ayah, matchStart: index));
        if (hits.length >= limit) break;
      }
    }
    return hits;
  }
}

const String _diacritics =
    '\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u08D3-\u08E1\u08E3-\u08FF';
const String _ornamentAndDigits = '\u06DD\u06DE\u0660-\u0669\u06F0-\u06F9';

final RegExp _strip = RegExp('[$_diacritics]');
final RegExp _stripOrnaments = RegExp('[$_ornamentAndDigits]');

/// Fold Arabic text to a form two spellings can be compared in.
///
/// Diacritics, tatweel, the ayah-number ornament and Arabic-Indic digits
/// are dropped; alef with any hamza becomes bare alef; alef maqsura
/// becomes ya; ta marbuta becomes ha; waw/ya with hamza lose the hamza.
String normalizeArabic(String input) {
  var out = input
      .replaceAll(_strip, '')
      .replaceAll(_stripOrnaments, '')
      .replaceAll('\u0640', '');
  out = out
      .replaceAll(RegExp('[\u0623\u0625\u0622\u0671]'), '\u0627')
      .replaceAll('\u0649', '\u064A')
      .replaceAll('\u0624', '\u0648')
      .replaceAll('\u0626', '\u064A')
      .replaceAll('\u0629', '\u0647');
  return out.replaceAll(RegExp(r'\s+'), ' ').trim();
}
