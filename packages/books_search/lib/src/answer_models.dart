/// One book a [AnswerResult] cites: where the sentence came from.
final class AnswerSource {
  const AnswerSource({
    required this.book,
    required this.author,
    required this.page,
    this.categoryLabel = '',
  });

  factory AnswerSource.fromJson(Map<String, Object?> json) => AnswerSource(
    book: _string(json['book']),
    author: _string(json['author']),
    page: _string(json['page']),
    categoryLabel: _string(json['category_label']),
  );

  final String book;
  final String author;
  final String page;

  /// تفسير / فقه / … when the service names the shelf.
  final String categoryLabel;

  static String _string(Object? value) => value is String ? value : '';
}

/// What the answer service said, in the shape the screen needs.
enum AnswerKind {
  /// A written answer with citations.
  answered,

  /// No passage in the books was close enough. Not a ruling, and not a
  /// statement that the books are silent on the question.
  insufficient,

  /// The question asks for a personal ruling; the app sends the reader to
  /// people qualified to give one.
  personal,

  /// The service or the connection failed.
  error,
}

/// One answer from the service: the text, the books it cites, and what to
/// say when there is no text.
final class AnswerResult {
  const AnswerResult({
    required this.kind,
    this.answer = '',
    this.sources = const <AnswerSource>[],
    this.confidence = 0,
    this.message = '',
    this.disclaimer = '',
  });

  const AnswerResult.error(String message)
    : this(kind: AnswerKind.error, message: message);

  final AnswerKind kind;
  final String answer;
  final List<AnswerSource> sources;
  final double confidence;

  /// The service's own line when there is no answer, shown as written.
  final String message;

  /// "ده بحث في كتب، مش فتوى …". Shown under every answer, answered or not.
  final String disclaimer;

  bool get hasAnswer => answer.trim().isNotEmpty;
}
