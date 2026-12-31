/// The answers the contract describes, written once and reused. They are
/// the only "server" in this test file: no test here opens a socket.
const String successBody = '''
{
  "query": "زكاة الدهب اللي في البيت بتتحسب ازاي",
  "results": [
    {
      "book": "الشرح الكبير",
      "author": "أحمد الدردير",
      "page": "1209",
      "snippet": "…نص المقطع زي ما هو…",
      "matched_terms": ["ذهب", "حساب"],
      "source_note": "OpenITI · نسخة مرقّمة · الصفحة كما في هذه النسخة · CC BY-NC-SA 4.0",
      "source_file": "1201Dardir.SharhKabir.Shamela0009-ara1"
    }
  ],
  "took_ms": 84,
  "notice": "بحث في الكتب، مش فتوى. النتايج نصوص من كتب مرقّمة زي ما هي.",
  "attribution": "الكتب من مشروع OpenITI المفتوح (CC BY-NC-SA 4.0)"
}
''';

const String emptyBody = '''
{"query": "حاجة ملهاش وجود", "results": [], "took_ms": 12,
 "notice": "بحث في الكتب، مش فتوى.", "attribution": "OpenITI · CC BY-NC-SA 4.0"}
''';

/// زاد المستقنع و عمدة الفقه come from the pack with no page numbers at all:
/// every passage of theirs has page `0`. The chapter heading is the citation.
const String noPageBody = '''
{
  "query": "زكاة الدهب اللي في البيت بتتحسب ازاي",
  "results": [
    {
      "book": "عمدة الفقه",
      "author": "ابن قدامة",
      "page": "0",
      "section": "باب زكاة الأثمان",
      "snippet": "وهي نوعان: ذهب وفضة ولا زكاة في الفضة حتى تبلغ مائتي درهم",
      "matched_terms": ["ذهب"],
      "source_note": "OpenITI · نسخة مرقّمة · CC BY-NC-SA 4.0",
      "source_file": "عمدة الفقه"
    },
    {
      "book": "زاد المستقنع",
      "author": "الحجاوي",
      "page": "0",
      "snippet": "نص بلا عنوان باب",
      "matched_terms": ["ذهب"],
      "source_note": "OpenITI · نسخة مرقّمة · CC BY-NC-SA 4.0",
      "source_file": "زاد المستقنع"
    }
  ],
  "took_ms": 40,
  "notice": "بحث في الكتب، مش فتوى.",
  "attribution": "الكتب من مشروع OpenITI المفتوح (CC BY-NC-SA 4.0)"
}
''';
