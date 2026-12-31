/// One passage the search service found, exactly as the digitised edition
/// has it.
///
/// Nothing here is generated: [snippet] is the text the service returned,
/// and [sourceNote] / [sourceFile] say which edition it came from. The
/// screen never rewrites a snippet, and never puts two passages together to
/// make one sentence.
final class BookHit {
  const BookHit({
    required this.book,
    required this.author,
    required this.page,
    required this.snippet,
    this.section = '',
    this.category = '',
    this.matchedTerms = const <String>[],
    this.sourceNote = '',
    this.sourceFile = '',
  });

  /// Reads one entry of the service's `results` array.
  ///
  /// A field the contract does not promise is optional here too: `category`
  /// is shown when the service sends it and skipped when it does not, and a
  /// missing `page` reads as an empty string rather than failing the whole
  /// answer. Values of the wrong type are ignored the same way, so one odd
  /// record cannot blank the screen.
  factory BookHit.fromJson(Map<String, Object?> json) => BookHit(
    book: _string(json['book']),
    author: _string(json['author']),
    page: _string(json['page']),
    snippet: _string(json['snippet']),
    section: _string(json['section']),
    category: _string(json['category']),
    matchedTerms: _strings(json['matched_terms']),
    sourceNote: _string(json['source_note']),
    sourceFile: _string(json['source_file']),
  );

  final String book;
  final String author;

  /// The page as this edition numbers it, a string on purpose: editions
  /// number pages in Arabic-Indic digits, in volumes, or as `1209`.
  final String page;

  /// The chapter heading the passage carries (`§ باب كذا`), when the edition
  /// numbers no page for it. Empty when the passage has no heading; the screen
  /// then cites the book alone.
  final String section;

  /// The passage, verbatim. Never trimmed into a paraphrase, never cut by
  /// the app: what the service sent is what the reader sees.
  final String snippet;

  /// تفسير / فقه / حديث … when the service says which shelf the book is on.
  final String category;

  /// The words the search matched, for the highlight. Empty is normal.
  final List<String> matchedTerms;

  /// The line under the result: which edition, which licence.
  final String sourceNote;

  /// The service's own file name for the edition. Not shown; kept so a
  /// report can name the exact source.
  final String sourceFile;

  /// A record with no text is not worth a card.
  bool get isBlank => snippet.trim().isEmpty && book.trim().isEmpty;

  static String _string(Object? value) => value is String ? value : '';

  static List<String> _strings(Object? value) => value is List
      ? [
          for (final item in value)
            if (item is String && item.trim().isNotEmpty) item,
        ]
      : const <String>[];
}

/// One successful answer from the service.
final class BookSearchAnswer {
  const BookSearchAnswer({
    required this.query,
    required this.results,
    this.tookMs,
    this.notice = '',
    this.attribution = '',
  });

  /// Reads the 200 body. Returns null when the body is not the object the
  /// contract describes, which the client reports as a bad response rather
  /// than as "no results": those are different things to a reader.
  static BookSearchAnswer? fromJson(Map<String, Object?> json) {
    final rawResults = json['results'];
    if (rawResults is! List) return null;
    final results = <BookHit>[
      for (final item in rawResults)
        if (item is Map) BookHit.fromJson(item.cast<String, Object?>()),
    ]..removeWhere((hit) => hit.isBlank);
    final took = json['took_ms'];
    return BookSearchAnswer(
      query: json['query'] is String ? json['query']! as String : '',
      results: results,
      tookMs: took is int ? took : null,
      notice: json['notice'] is String ? json['notice']! as String : '',
      attribution: json['attribution'] is String
          ? json['attribution']! as String
          : '',
    );
  }

  /// The query the service actually ran.
  final String query;
  final List<BookHit> results;
  final int? tookMs;

  /// The service's own line about what this is. Shown under an empty answer.
  final String notice;

  /// The licence line, shown once at the bottom of the screen.
  final String attribution;

  bool get isEmpty => results.isEmpty;
}

/// Why a search did not produce an answer, in the words the reader sees.
///
/// [offline] and [network] deliberately share a message and are kept apart
/// so a test (and a bug report) can tell "we never sent it" from "we sent it
/// and it failed". Neither ever reads as "no results": an empty answer and a
/// failed search must not look the same to someone looking for a ruling.
enum BookSearchProblem {
  emptyQuery('اكتب كلمة أو جملة الأول، وبعدها دوّر.'),
  offline('محتاج نت عشان تدوّر في الكتب'),
  network('محتاج نت عشان تدوّر في الكتب'),
  tooManyRequests('استنى شوية وجرب تاني'),
  serviceUnavailable('الخدمة مش متاحة دلوقتي'),
  badRequest('الطلب مش مظبوط، جرّب تكتبه بشكل تاني'),
  badResponse('مش فاهمين رد الخدمة، جرّب تاني'),
  notConfigured('البحث في الكتب مش متاح في النسخة دي');

  const BookSearchProblem(this.messageAr);

  /// What the screen says. Written once here so every caller says the same
  /// thing, and so no caller can say "مفيش نتايج" about a failed search.
  final String messageAr;

  /// Whether trying the same search again could work.
  bool get retryable => switch (this) {
    emptyQuery || badRequest || notConfigured => false,
    offline || network || tooManyRequests || serviceUnavailable => true,
    badResponse => true,
  };
}

/// What a search produced: an answer, or the reason there is none.
sealed class BookSearchOutcome {
  const BookSearchOutcome();
}

/// The service answered. [answer] may hold zero results: that is an answer,
/// and the screen says "ملقيتش نص قريب", never "مفيش نتايج".
final class BookSearchSuccess extends BookSearchOutcome {
  const BookSearchSuccess(this.answer);
  final BookSearchAnswer answer;
}

/// The search did not produce an answer.
final class BookSearchFailure extends BookSearchOutcome {
  const BookSearchFailure(this.problem);
  final BookSearchProblem problem;
}
