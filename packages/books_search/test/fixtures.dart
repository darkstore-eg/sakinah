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
