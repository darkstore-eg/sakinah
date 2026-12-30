import 'answer_client.dart';
import 'answer_models.dart';
import 'models.dart';

/// One question, answered as far as the phone can go.
///
/// [result] is what the answer service said. [passages] are what the
/// on-device index found, kept so the screen can still show the books when
/// the answer itself could not be fetched: a reader offline gets the
/// passages, not an empty screen.
final class BooksAskOutcome {
  const BooksAskOutcome({
    required this.result,
    this.passages = const <BookHit>[],
    this.answerUnavailable = false,
  });

  final AnswerResult result;
  final List<BookHit> passages;

  /// True when the local search found text but the answer did not arrive
  /// (no connection, service down): the screen shows the passages and says
  /// the answer needs a connection.
  final bool answerUnavailable;
}

/// Finds the passages on the device, then asks the service to write an
/// answer from them.
///
/// The order is the point: the books are searched here, the answer is
/// written from the passages that search found, and the service never
/// invents a passage of its own.
final class BooksAsker {
  const BooksAsker({required this.search, required this.answer});

  /// The on-device search. Returns the passages for a question, best first.
  final List<BookHit> Function(String question) search;

  final AnswerClient answer;

  Future<BooksAskOutcome> ask(String question) async {
    final List<BookHit> hits;
    try {
      hits = search(question);
    } on Object {
      // A broken or missing index must not look like an empty library.
      return const BooksAskOutcome(
        result: AnswerResult.error('مش لاقي الفهرس على الجهاز'),
      );
    }
    final passages = <Map<String, Object?>>[
      for (var i = 0; i < hits.length && i < 8; i++)
        <String, Object?>{
          'n': i + 1,
          'book': hits[i].book,
          'author': hits[i].author,
          'page': hits[i].page,
          'text': hits[i].snippet,
          if (hits[i].category.isNotEmpty) 'category_label': hits[i].category,
        },
    ];
    final result = await answer.ask(question, passages: passages);
    return BooksAskOutcome(
      result: result,
      passages: hits,
      answerUnavailable: result.kind == AnswerKind.error && hits.isNotEmpty,
    );
  }
}
