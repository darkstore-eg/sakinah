"""Search engine for "duor fil kotob" (search the books).

No model, no external API. Arabic normalization + SQLite FTS5 (BM25) over
600-character chunks, with a document-frequency cut-off so very common words
do not force a full-index scan.
"""
import re
import sqlite3
import threading
import time

TASHKEEL = re.compile(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]')

DIALECT = {
    "الدهب": "ذهب", "دهب": "ذهب", "ميه": "ماء", "مية": "ماء",
    "صايم": "صائم", "صايمة": "صائمة",
    # The question uses today's word; the matn uses the classical one. Measured
    # on the eval set: "حكم الغنا والمزيكا" found nothing until these were added.
    "الغنا": ("غناء", "مله", "ملهاه", "مزمار", "طنبور", "معازف", "لهو"),
    "غنا": ("غناء", "مله", "ملهاه", "مزمار", "طنبور", "معازف", "لهو"),
    "المزيكا": ("موسيقي", "مله", "ملهاه", "مزمار", "طنبور", "معازف"),
    "مزيكا": ("موسيقي", "مله", "ملهاه", "مزمار", "طنبور", "معازف"),
    "بالتقسيط": ("تقسيط", "اقساط", "نسيئه", "بالاجل"),
    "تقسيط": ("اقساط", "نسيئه", "بالاجل"),
    "اقساط": ("تقسيط", "نسيئه"),
    "الوالدين": ("بر",),
    "ازاي": "كيف", "إزاي": "كيف", "ايه": "ما", "إيه": "ما", "اللي": "الذي",
    "ينفع": "يجوز", "عشان": "لاجل", "الست": "المراة", "كدب": "كذب",
    "حلفت": "حلف", "فاتتني": "فاتت", "افطرت": "افطر", "متعمد": "عمدا",
    "اتيمم": "تيمم", "الوحيده": "وحيد", "بالكلام": "لفظ", "بتتحسب": "حساب",
    "بتحوز": "حاز", "ودان": "اذن", "نسيت": "نسي",
    "ابليكيشن": "تطبيق", "موبايل": "هاتف", "فلوس": "مال", "عيال": "اولاد",
}

_STOPWORDS_RAW = (
    "هل في من على عن الى ان انا انت هو هي ما ماذا لو كان كانت فيه فيها به بها "
    "هذا هذه ذلك التي الذي ثم لكن كده يعني ممكن يجوز حكم ايه ازاي عشان شيء اعمل اذا "
    "قال قلت عنه منها بها عليها الي ايضا كما بين ذلك اللي اللى كده كدا"
)

NOTICE = "بحث في الكتب، مش فتوى. النتايج نصوص من كتب مرقّمة زي ما هي."
ATTRIBUTION = ("الكتب من مشروع OpenITI المفتوح (CC BY-NC-SA 4.0) · "
               "https://creativecommons.org/licenses/by-nc-sa/4.0/ · "
               "https://zenodo.org/records/18613982")

# Book-level classification. All 26 works were chosen by hand, so the genre of
# each one is a fact about the book we picked, not a guess about a passage.
# Deliberately not called a "layer": this says what kind of book it is, not how
# authoritative it is. Ordering of results stays by relevance.
CATEGORY_RULES = (
    ("Taysir", "tafsir", "تفسير"),
    ("تفسير القرآن العظيم", "tafsir", "تفسير"),
    ("جامع البيان", "tafsir", "تفسير"),
    ("مفاتيح الغيب", "tafsir", "تفسير"),
    ("تفسير القرطبي", "tafsir", "تفسير"),
    ("صحيح مسلم", "hadith_commentary", "شرح حديث"),
    ("تحفة الأحوذي", "hadith_commentary", "شرح حديث"),
    ("عون المعبود", "hadith_commentary", "شرح حديث"),
    ("زاد المعاد", "sirah", "سيرة"),
    ("إحياء علوم الدين", "adab", "أدب"),
    ("الأذكار", "adab", "أدب"),
    ("رياض الصالحين", "adab", "أدب"),
    ("الموافقات", "fiqh", "فقه"),
    ("إعلام الموقعين", "fiqh", "فقه"),
    ("الأشباه والنظائر", "fiqh", "فقه"),
    ("مجموع الفتاوى", "fiqh", "فقه"),
    ("الفتاوى الهندية", "fiqh", "فقه"),
    ("المجموع شرح المهذب", "fiqh", "فقه"),
    ("المغني", "fiqh", "فقه"),
    ("الهداية في شرح", "fiqh", "فقه"),
    ("بدائع الصنائع", "fiqh", "فقه"),
    ("رد المحتار", "fiqh", "فقه"),
    ("الروض المربع", "fiqh", "فقه"),
    ("المبدع في شرح", "fiqh", "فقه"),
    ("اختصار المدونة", "fiqh", "فقه"),
)
CATEGORY_EXACT = {"الأم": ("fiqh", "فقه")}


def classify(book):
    """Genre of the book itself, or (None, None) when it is not one we chose."""
    if book in CATEGORY_EXACT:
        return CATEGORY_EXACT[book]
    for needle, category, label in CATEGORY_RULES:
        if needle in book:
            return category, label
    return None, None



def is_displayable(book, author):
    """Display a result when it has a nonblank book name."""
    return bool(book and book.strip())

MAX_TERMS = 12
DF_CUTOFF = 0.10   # measured: same top-5 quality as no cut-off, ~40% faster tail
SNIPPET_CHARS = 260


def normalize(text):
    text = TASHKEEL.sub('', text)
    text = re.sub('[إأآٱ]', 'ا', text)
    text = re.sub('[ىئ]', 'ي', text)
    text = re.sub('ؤ', 'و', text)
    text = re.sub('ة', 'ه', text)
    text = re.sub('[^\u0621-\u064A0-9 ]', ' ', text)
    return re.sub(r'\s+', ' ', text).strip()


STOPWORDS = {normalize(w) for w in _STOPWORDS_RAW.split()}


def query_terms(query):
    """Terms to search for.

    The dialect map is applied *before* the stopword filter: words like "ازاي"
    are both a stopword and a dialect form of "كيف", and dropping them first
    loses the mapping. The stopword form is still not searched on its own.
    """
    terms = []
    for tok in normalize(query).split():
        if len(tok) < 2:
            continue
        mapped = DIALECT.get(tok)
        if tok not in STOPWORDS and tok not in terms:
            terms.append(tok)
        # a mapping may be one word or several synonyms (see DIALECT below)
        for extra in ([mapped] if isinstance(mapped, str) else (mapped or ())):
            if extra and extra not in terms:
                terms.append(extra)
    return terms[:MAX_TERMS]


def chunk_text(text, size=600, overlap=120):
    text = text.strip()
    if len(text) <= size:
        return [text] if text else []
    return [text[i:i + size] for i in range(0, len(text), size - overlap)]


def make_snippet(text, terms, width=SNIPPET_CHARS):
    low = normalize(text)
    pos = -1
    for t in terms:
        p = low.find(t)
        if p >= 0 and (pos < 0 or p < pos):
            pos = p
    if pos < 0:
        return text[:width].strip()
    start = max(0, pos - width // 3)
    return text[start:start + width].strip()


class SearchEngine:
    def __init__(self, db_path):
        self.db_path = db_path
        self._local = threading.local()
        self.n_docs = self._conn().execute("select count(*) from p").fetchone()[0]
        self._df_cache = {}
        # Pre-computed document frequencies for the frequent terms (built by
        # build_index.py). Avoids a full posting-list count per query term.
        self._df_table = {}
        try:
            self._df_table = {t: d for t, d in
                              self._conn().execute("select term, doc from df")}
        except sqlite3.Error:
            self._df_table = {}

    def _conn(self):
        conn = getattr(self._local, "conn", None)
        if conn is None:
            conn = sqlite3.connect(self.db_path, check_same_thread=False)
            conn.execute("PRAGMA query_only=1")
            conn.execute("PRAGMA cache_size=-64000")
            self._local.conn = conn
        return conn

    def _df(self, term):
        if term in self._df_table:
            return self._df_table[term]
        if term in self._df_cache:
            return self._df_cache[term]
        n = self._conn().execute(
            "select count(*) from f where f match ?", ('"%s"' % term,)
        ).fetchone()[0]
        if len(self._df_cache) > 20000:
            self._df_cache.clear()
        self._df_cache[term] = n
        return n

    def _phrases(self, query, limit=3):
        """Two-word phrases from the question, searched as FTS5 phrases.

        Ranking each word on its own lets a passage that repeats a common word
        outrank the passage that actually contains the phrase the user typed
        ("دخول الخلاء", "صلاة المغرب"). A phrase hit is worth more than a word hit.
        """
        toks = [t for t in normalize(query).split() if len(t) > 2 and t not in STOPWORDS]
        out = []
        for a, b in zip(toks, toks[1:]):
            phrase = a + ' ' + b
            if phrase not in out:
                out.append(phrase)
        return out[:limit]

    def _usable_terms(self, terms):
        keep = [t for t in terms if self._df(t) <= DF_CUTOFF * self.n_docs]
        return keep or terms

    def search(self, query, limit=5):
        started = time.perf_counter()
        terms = query_terms(query)
        if not terms:
            return {"query": query, "results": [], "took_ms": 0,
                    "note": "الاستعلام قصير جدًا"}
        usable = self._usable_terms(terms)
        parts = ['"%s"' % t for t in usable] + ['"%s"' % p for p in self._phrases(query)]
        expr = " OR ".join(parts)
        rows = self._conn().execute(
            "select p.book, p.author, p.page, p.text, p.source, p.srcfile "
            "from f join p on p.id = f.rowid where f match ? "
            "order by bm25(f) limit ?", (expr, max(limit * 4, 20))).fetchall()
        results = []
        for book, author, page, text, source, srcfile in rows:
            if not is_displayable(book, author):
                continue
            if len(results) >= limit:
                break
            low = normalize(text)
            matched = [t for t in terms if t in low]
            category, category_label = classify(book)
            results.append({
                "book": book,
                "category": category,
                "category_label": category_label,
                "author": author,
                "page": page.lstrip("0") or page,
                "snippet": make_snippet(text, matched or terms),
                "matched_terms": matched,
                "source_note": "OpenITI · نسخة مرقّمة · الصفحة كما في هذه النسخة · "
                               "CC BY-NC-SA 4.0",
                "source_file": srcfile,
            })
        took = int((time.perf_counter() - started) * 1000)
        return {
            "query": query,
            "results": results,
            "took_ms": took,
            "notice": NOTICE,
            "attribution": ATTRIBUTION,
        }
