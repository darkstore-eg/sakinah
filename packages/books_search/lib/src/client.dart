import 'dart:convert';

import 'models.dart';

/// One HTTP answer, as the client needs it: the status, the body, and the
/// one header it acts on.
final class BooksHttpAnswer {
  const BooksHttpAnswer({
    required this.statusCode,
    required this.body,
    this.retryAfterSeconds,
  });

  final int statusCode;
  final String body;

  /// `Retry-After`, in seconds, when the service sent it.
  final int? retryAfterSeconds;
}

/// Performs one GET. The app supplies the real one (`dart:io`); tests
/// supply a fake, which is why no test here touches the network.
typedef BooksHttpGet = Future<BooksHttpAnswer> Function(
  Uri url,
  Duration timeout,
);

/// Says whether there is a connection at all, before a request is sent.
///
/// Null on the client means "do not probe": the search goes out and a
/// failure comes back as [BookSearchProblem.network]. The app passes a real
/// probe, so an offline tap never leaves the phone.
typedef BooksNetworkProbe = Future<bool> Function(Uri url);

/// Waits. Injectable so a test of the 429 retry does not sleep.
typedef BooksWait = Future<void> Function(Duration duration);

/// The client for the books search service.
///
/// One endpoint, `GET {base}/search?q=…&limit=5`, and the rules the contract
/// sets: the query is trimmed and cut to 200 characters before it is sent,
/// a missing connection sends nothing, a 429 waits `Retry-After` and retries
/// once, and everything else maps to one of the messages in
/// [BookSearchProblem].
///
/// Nothing is stored: no cache, no history, no last answer. The passages
/// carry a licence, and keeping a copy on the device would make a second one.
final class BooksSearchClient {
  BooksSearchClient({
    required this.baseUrl,
    required this.httpGet,
    this.networkProbe,
    BooksWait? wait,
    this.timeout = const Duration(seconds: 10),
    this.limit = 5,
  }) : _wait = wait ?? Future<void>.delayed;

  /// The service root, e.g. `https://books.example.org`. An empty string
  /// means the build has no service, and every search fails with
  /// [BookSearchProblem.notConfigured] without a request.
  final String baseUrl;

  /// The contract's ten seconds. After that a search counts as a failed
  /// connection, not as a slow answer.
  final Duration timeout;

  /// Five, the contract's default. The service caps it at ten.
  final int limit;

  /// Performs the request. The app passes the HTTPS one; a test passes a
  /// fake and never opens a socket.
  final BooksHttpGet httpGet;

  /// Asks whether a connection exists before the request goes out. Null
  /// skips the question.
  final BooksNetworkProbe? networkProbe;
  final BooksWait _wait;

  /// The longest query the service accepts.
  static const int maxQueryLength = 200;

  /// The longest `Retry-After` worth waiting for. A service that asks for
  /// longer than this gets the "استنى شوية" message instead of a screen
  /// that looks frozen for a minute.
  static const int maxRetryAfterSeconds = 30;

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  Future<BookSearchOutcome> search(String rawQuery) async {
    if (!isConfigured) {
      return const BookSearchFailure(BookSearchProblem.notConfigured);
    }
    final query = _cleanQuery(rawQuery);
    if (query.isEmpty) {
      return const BookSearchFailure(BookSearchProblem.emptyQuery);
    }
    final uri = _searchUri(query);

    final probe = networkProbe;
    if (probe != null) {
      bool online;
      try {
        online = await probe(uri);
      } on Object {
        online = false;
      }
      if (!online) {
        return const BookSearchFailure(BookSearchProblem.offline);
      }
    }

    try {
      var answer = await httpGet(uri, timeout);
      if (answer.statusCode == 429) {
        final retryAfter = answer.retryAfterSeconds;
        // One retry, and only when the service said how long to wait: a
        // blind retry against a service that is refusing is how a client
        // makes a rate limit worse.
        if (retryAfter == null || retryAfter > maxRetryAfterSeconds) {
          return const BookSearchFailure(BookSearchProblem.tooManyRequests);
        }
        await _wait(Duration(seconds: retryAfter));
        answer = await httpGet(uri, timeout);
      }
      return _read(answer);
    } on Object {
      // Offline, DNS, TLS, a timeout, a connection reset: all one thing to
      // the reader.
      return const BookSearchFailure(BookSearchProblem.network);
    }
  }

  /// Trimmed, and cut to [maxQueryLength] before it is sent, so a long
  /// pasted question is searched instead of rejected.
  static String _cleanQuery(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length <= maxQueryLength) return trimmed;
    return trimmed.substring(0, maxQueryLength).trim();
  }

  Uri _searchUri(String query) {
    final base = Uri.parse(baseUrl.trim());
    final path = base.path.endsWith('/')
        ? '${base.path}search'
        : '${base.path.isEmpty ? '' : base.path}/search';
    return base.replace(
      path: path.isEmpty ? '/search' : path,
      queryParameters: <String, String>{'q': query, 'limit': '$limit'},
    );
  }

  BookSearchOutcome _read(BooksHttpAnswer answer) {
    switch (answer.statusCode) {
      case 200:
        final Object? decoded;
        try {
          decoded = jsonDecode(answer.body);
        } on FormatException {
          return const BookSearchFailure(BookSearchProblem.badResponse);
        }
        if (decoded is! Map) {
          return const BookSearchFailure(BookSearchProblem.badResponse);
        }
        final parsed = BookSearchAnswer.fromJson(
          decoded.cast<String, Object?>(),
        );
        if (parsed == null) {
          return const BookSearchFailure(BookSearchProblem.badResponse);
        }
        return BookSearchSuccess(parsed);
      case 400:
        return const BookSearchFailure(BookSearchProblem.badRequest);
      case 429:
        return const BookSearchFailure(BookSearchProblem.tooManyRequests);
      case 503:
        return const BookSearchFailure(BookSearchProblem.serviceUnavailable);
      default:
        return const BookSearchFailure(BookSearchProblem.network);
    }
  }
}
