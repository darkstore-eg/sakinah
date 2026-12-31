// On-device book search: the Dart side of the same index the server builds.
//
// Drop this file into the app, open a pack built by make_pack.py, and call
// search(q) — it returns exactly the JSON shape the "دوّر في الكتب" screen
// already expects from GET {base}/search.
//
// NOT COMPILED OR RUN YET: there is no Dart SDK where this was written. Day 1
// of the plan is to compile it and compare its output with search.py on the
// 102-question set (q80.json + eval100.py) before shipping.
//
// Dependencies: sqlite3 (package:sqlite3) plus sqlite3_flutter_libs so FTS5 is
// present on every Android/iOS version instead of relying on the system SQLite.

import 'package:sqlite3/sqlite3.dart';

import 'citation.dart';

const String kNotice =
    'بحث في الكتب، مش فتوى. النتايج نصوص من كتب مرقّمة زي ما هي.';
const String kAttribution =
    'الكتب من مشروع OpenITI المفتوح (CC BY-NC-SA 4.0) · '
    'https://creativecommons.org/licenses/by-nc-sa/4.0/ · '
    'https://zenodo.org/records/18613982';

const int kMaxTerms = 12;
const double kDfCutoff = 0.10;
const int kSnippetChars = 260;
const int kMaxQueryChars = 200;

final RegExp _tashkeel = RegExp(
  r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
);
final RegExp _alef = RegExp('[إأآٱ]');
final RegExp _ya = RegExp('[ىئ]');
final RegExp _nonArabic = RegExp(r'[^\u0621-\u064A0-9 ]');
final RegExp _spaces = RegExp(r'\s+');
final RegExp _arabicTitle = RegExp(r'[\u0621-\u064A]');

/// Dialect and spelling folds. Must stay identical to DIALECT in search.py:
/// the index was built with this mapping applied to the text.
const Map<String, String> kDialect = {
  'الدهب': 'ذهب',
  'دهب': 'ذهب',
  'ميه': 'ماء',
  'مية': 'ماء',
  'صايم': 'صائم',
  'صايمة': 'صائمة',
  'الغنا': 'غناء',
  'المزيكا': 'موسيقى',
  'ازاي': 'كيف',
  'إزاي': 'كيف',
  'ايه': 'ما',
  'إيه': 'ما',
  'اللي': 'الذي',
  'ينفع': 'يجوز',
  'عشان': 'لاجل',
  'الست': 'المراة',
  'كدب': 'كذب',
  'حلفت': 'حلف',
  'فاتتني': 'فاتت',
  'افطرت': 'افطر',
  'متعمد': 'عمدا',
  'اتيمم': 'تيمم',
  'الوحيده': 'وحيد',
  'بالكلام': 'لفظ',
  'بتتحسب': 'حساب',
  'بتحوز': 'حاز',
  'ودان': 'اذن',
  'نسيت': 'نسي',
  'ابليكيشن': 'تطبيق',
  'موبايل': 'هاتف',
  'فلوس': 'مال',
  'عيال': 'اولاد',
};

const String _stopwordsRaw =
    'هل في من على عن الى ان انا انت هو هي ما ماذا لو كان كانت فيه فيها به بها '
    'هذا هذه ذلك التي الذي ثم لكن كده يعني ممكن يجوز حكم ايه ازاي عشان شيء اعمل اذا '
    'قال قلت عنه منها بها عليها الي ايضا كما بين ذلك اللي اللى كده كدا';

/// Book-level genre. A fact about the book we picked, not a guess about a
/// passage, and not an ordering of authority.
const List<List<String>> _categoryRules = [
  ['Taysir', 'tafsir', 'تفسير'],
  ['تفسير القرآن العظيم', 'tafsir', 'تفسير'],
  ['جامع البيان', 'tafsir', 'تفسير'],
  ['مفاتيح الغيب', 'tafsir', 'تفسير'],
  ['تفسير القرطبي', 'tafsir', 'تفسير'],
  ['صحيح مسلم', 'hadith_commentary', 'شرح حديث'],
  ['تحفة الأحوذي', 'hadith_commentary', 'شرح حديث'],
  ['عون المعبود', 'hadith_commentary', 'شرح حديث'],
  ['زاد المعاد', 'sirah', 'سيرة'],
  ['إحياء علوم الدين', 'adab', 'أدب'],
  ['الأذكار', 'adab', 'أدب'],
  ['رياض الصالحين', 'adab', 'أدب'],
  ['الموافقات', 'fiqh', 'فقه'],
  ['إعلام الموقعين', 'fiqh', 'فقه'],
  ['الأشباه والنظائر', 'fiqh', 'فقه'],
  ['مجموع الفتاوى', 'fiqh', 'فقه'],
  ['الفتاوى الهندية', 'fiqh', 'فقه'],
  ['المجموع شرح المهذب', 'fiqh', 'فقه'],
  ['المغني', 'fiqh', 'فقه'],
  ['الهداية في شرح', 'fiqh', 'فقه'],
  ['بدائع الصنائع', 'fiqh', 'فقه'],
  ['رد المحتار', 'fiqh', 'فقه'],
  ['الروض المربع', 'fiqh', 'فقه'],
  ['المبدع في شرح', 'fiqh', 'فقه'],
  ['اختصار المدونة', 'fiqh', 'فقه'],
];

String normalize(String text) {
  var out = text.replaceAll(_tashkeel, '');
  out = out.replaceAll(_alef, 'ا');
  out = out.replaceAll(_ya, 'ي');
  out = out.replaceAll('ؤ', 'و');
  out = out.replaceAll('ة', 'ه');
  out = out.replaceAll(_nonArabic, ' ');
  return out.replaceAll(_spaces, ' ').trim();
}

final Set<String> _stopwords = _stopwordsRaw
    .split(' ')
    .map(normalize)
    .where((w) => w.isNotEmpty)
    .toSet();

/// Terms to search for.
///
/// The dialect map is applied before the stopword filter: a word like "ازاي" is
/// both a stopword and a dialect form of "كيف", and filtering first loses the
/// mapping. Must stay identical to query_terms() in search.py.
List<String> queryTerms(String query) {
  final terms = <String>[];
  for (final tok in normalize(query).split(' ')) {
    if (tok.length < 2) continue;
    final mapped = kDialect[tok];
    if (!_stopwords.contains(tok) && !terms.contains(tok)) terms.add(tok);
    if (mapped != null && !terms.contains(mapped)) terms.add(mapped);
  }
  return terms.take(kMaxTerms).toList();
}

List<String> classify(String book) {
  for (final rule in _categoryRules) {
    if (book.contains(rule[0])) return [rule[1], rule[2]];
  }
  if (book == 'الأم') return ['fiqh', 'فقه'];
  return const <String>[];
}

bool isDisplayable(String book, String author) =>
    book.isNotEmpty &&
    _arabicTitle.hasMatch(book) &&
    author != '' &&
    author != '?' &&
    author != 'NODATA';

String makeSnippet(
  String text,
  List<String> terms, [
  int width = kSnippetChars,
]) {
  final low = normalize(text);
  var pos = -1;
  for (final t in terms) {
    final p = low.indexOf(t);
    if (p >= 0 && (pos < 0 || p < pos)) pos = p;
  }
  if (pos < 0) {
    return text.substring(0, text.length < width ? text.length : width).trim();
  }
  final start = pos - width ~/ 3;
  final from = start < 0 ? 0 : start;
  final to = from + width > text.length ? text.length : from + width;
  return text.substring(from, to).trim();
}

class BookSearch {
  BookSearch(String dbPath)
    : _db = sqlite3.open(dbPath, mode: OpenMode.readOnly) {
    _nDocs = _db.select('select count(*) as n from p').first['n'] as int;
    try {
      for (final row in _db.select('select term, doc from df')) {
        _df[row['term'] as String] = row['doc'] as int;
      }
    } catch (_) {
      // a pack built without the df table still works, just slower
    }
  }

  final Database _db;
  late final int _nDocs;
  final Map<String, int> _df = {};

  int get passageCount => _nDocs;

  int _dfOf(String term) {
    final cached = _df[term];
    if (cached != null) return cached;
    final rows = _db.select('select count(*) as n from f where f match ?', [
      '"$term"',
    ]);
    return rows.first['n'] as int;
  }

  List<String> _usable(List<String> terms) {
    final keep = terms.where((t) => _dfOf(t) <= kDfCutoff * _nDocs).toList();
    return keep.isEmpty ? terms : keep;
  }

  /// The same object GET /search returns, so the screen needs no changes.
  Map<String, dynamic> search(String query, {int limit = 5}) {
    final started = DateTime.now().microsecondsSinceEpoch;
    final q = query.trim();
    if (q.isEmpty) {
      return {'error': 'missing q'};
    }
    if (q.length > kMaxQueryChars) {
      return {'error': 'query longer than $kMaxQueryChars characters'};
    }
    final terms = queryTerms(q);
    if (terms.isEmpty) {
      return {
        'query': q,
        'results': <Map<String, dynamic>>[],
        'took_ms': 0,
        'note': 'الاستعلام قصير جدًا',
        'notice': kNotice,
        'attribution': kAttribution,
      };
    }
    final usable = _usable(terms);
    final expr = usable.map((t) => '"$t"').join(' OR ');
    final rows = _db.select(
      'select p.book, p.author, p.page, p.text, p.source, p.srcfile, '
      'bm25(f) as rank '
      'from f join p on p.id = f.rowid where f match ? '
      'order by bm25(f) limit ?',
      [expr, limit * 4 < 20 ? 20 : limit * 4],
    );
    final results = <Map<String, dynamic>>[];
    for (final row in rows) {
      final book = (row['book'] as String?) ?? '';
      final author = (row['author'] as String?) ?? '';
      if (!isDisplayable(book, author)) continue;
      if (results.length >= limit) break;
      final text = (row['text'] as String?) ?? '';
      final low = normalize(text);
      final matched = terms.where((t) => low.contains(t)).toList();
      final category = classify(book);
      final rawPage = (row['page'] as String?) ?? '';
      final page = rawPage.replaceFirst(RegExp(r'^0+'), '');
      results.add({
        'book': book,
        'category': category.isEmpty ? null : category[0],
        'category_label': category.isEmpty ? null : category[1],
        'author': author,
        'page': page.isEmpty ? rawPage : page,
        'section': sectionHeading(text),
        'snippet': makeSnippet(text, matched.isEmpty ? terms : matched),
        'matched_terms': matched,
        'source_note': 'OpenITI · نسخة مرقّمة · الصفحة كما في هذه النسخة · CC BY-NC-SA 4.0',
        'source_file': (row['srcfile'] as String?) ?? '',
        // Lower is better (SQLite's bm25). Carried so a search across the
        // bundled index and the downloaded packs can order one merged list
        // instead of four lists in a row.
        'score': row['rank'] is num ? (row['rank'] as num).toDouble() : 0.0,
      });
    }
    final took = (DateTime.now().microsecondsSinceEpoch - started) ~/ 1000;
    return {
      'query': q,
      'results': results,
      'took_ms': took,
      'notice': kNotice,
      'attribution': kAttribution,
    };
  }

  void close() => _db.dispose();
}
