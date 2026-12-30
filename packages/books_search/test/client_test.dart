import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_books_search/sakina_books_search.dart';

import 'fixtures.dart';

/// A fake transport that records what was asked for and answers from a list.
final class _FakeServer {
  _FakeServer(this.answers);

  final List<Object> answers;
  final List<Uri> requests = <Uri>[];

  /// Every wait the client asked for, so a test can check the 429 rule
  /// without sleeping.
  final List<Duration> waits = <Duration>[];

  Future<BooksHttpAnswer> get(Uri url, Duration timeout) async {
    requests.add(url);
    final next = answers.isEmpty ? answers.last : answers.removeAt(0);
    if (next is BooksHttpAnswer) return next;
    throw next;
  }

  Future<void> wait(Duration duration) async => waits.add(duration);
}

BooksHttpAnswer ok(String body) => BooksHttpAnswer(statusCode: 200, body: body);

BooksHttpAnswer status(int code, {int? retryAfter}) => BooksHttpAnswer(
  statusCode: code,
  body: '{"error":"x"}',
  retryAfterSeconds: retryAfter,
);

void main() {
  late _FakeServer server;

  BooksSearchClient clientWith({
    List<Object> answers = const <Object>[],
    BooksNetworkProbe? probe,
    String baseUrl = 'https://books.example.org',
  }) {
    server = _FakeServer(<Object>[...answers]);
    return BooksSearchClient(
      baseUrl: baseUrl,
      httpGet: server.get,
      networkProbe: probe,
      wait: server.wait,
    );
  }

  group('a successful search', () {
    test('parses the answer the contract describes', () async {
      final client = clientWith(answers: [ok(successBody)]);
      final outcome = await client.search('زكاة الدهب');
      expect(outcome, isA<BookSearchSuccess>());
      final answer = (outcome as BookSearchSuccess).answer;
      expect(answer.query, 'زكاة الدهب اللي في البيت بتتحسب ازاي');
      expect(answer.results, hasLength(1));
      final hit = answer.results.single;
      expect(hit.book, 'الشرح الكبير');
      expect(hit.author, 'أحمد الدردير');
      expect(hit.page, '1209');
      expect(hit.snippet, contains('نص المقطع'));
      expect(hit.matchedTerms, ['ذهب', 'حساب']);
      expect(hit.sourceNote, contains('CC BY-NC-SA'));
      expect(hit.sourceFile, startsWith('1201Dardir'));
      expect(answer.tookMs, 84);
      expect(answer.attribution, contains('OpenITI'));
    });

    test('asks the endpoint the contract names', () async {
      final client = clientWith(answers: [ok(successBody)]);
      await client.search('  زكاة  ');
      expect(server.requests, hasLength(1));
      final uri = server.requests.single;
      expect(uri.path, '/search');
      expect(uri.queryParameters['q'], 'زكاة');
      expect(uri.queryParameters['limit'], '5');
    });

    test('keeps a base path instead of dropping it', () async {
      final client = clientWith(
        answers: [ok(successBody)],
        baseUrl: 'https://books.example.org/api',
      );
      await client.search('زكاة');
      expect(server.requests.single.path, '/api/search');
    });

    test('an empty result set is an answer, not a failure', () async {
      final client = clientWith(answers: [ok(emptyBody)]);
      final outcome = await client.search('حاجة ملهاش وجود');
      expect(outcome, isA<BookSearchSuccess>());
      expect((outcome as BookSearchSuccess).answer.isEmpty, isTrue);
      expect(outcome.answer.notice, isNotEmpty);
    });

    test('a record with no text is dropped rather than shown blank', () async {
      const body = '''
{"results":[{"book":"","snippet":"","page":""},{"book":"ك","snippet":"نص"}]}
''';
      final client = clientWith(answers: [ok(body)]);
      final answer = ((await client.search('نص')) as BookSearchSuccess).answer;
      expect(answer.results, hasLength(1));
      expect(answer.results.single.book, 'ك');
    });
  });

  group('the query is cleaned before it is sent', () {
    test('an empty query is never sent', () async {
      final client = clientWith(answers: [ok(successBody)]);
      final outcome = await client.search('   ');
      expect(
        (outcome as BookSearchFailure).problem,
        BookSearchProblem.emptyQuery,
      );
      expect(server.requests, isEmpty);
    });

    test('a long query is cut to the 200 the service accepts', () async {
      final client = clientWith(answers: [ok(successBody)]);
      await client.search('ا' * 260);
      expect(server.requests.single.queryParameters['q'], hasLength(200));
    });

    test('a build with no address sends nothing', () async {
      final client = clientWith(answers: [ok(successBody)], baseUrl: '');
      final outcome = await client.search('زكاة');
      expect(
        (outcome as BookSearchFailure).problem,
        BookSearchProblem.notConfigured,
      );
      expect(server.requests, isEmpty);
    });
  });

  group('the failures', () {
    test('no connection: the request is never sent', () async {
      final client = clientWith(
        answers: [ok(successBody)],
        probe: (url) async => false,
      );
      final outcome = await client.search('زكاة');
      expect((outcome as BookSearchFailure).problem, BookSearchProblem.offline);
      expect(server.requests, isEmpty);
    });

    test('a probe that throws reads as no connection', () async {
      final client = clientWith(
        answers: [ok(successBody)],
        probe: (url) async => throw StateError('dns'),
      );
      final outcome = await client.search('زكاة');
      expect((outcome as BookSearchFailure).problem, BookSearchProblem.offline);
      expect(server.requests, isEmpty);
    });

    test('429 waits Retry-After and retries once', () async {
      final client = clientWith(
        answers: [status(429, retryAfter: 3), ok(successBody)],
      );
      final outcome = await client.search('زكاة');
      expect(outcome, isA<BookSearchSuccess>());
      expect(server.requests, hasLength(2));
      expect(server.waits, [const Duration(seconds: 3)]);
    });

    test('a second 429 gives the wait-a-bit message', () async {
      final client = clientWith(
        answers: [status(429, retryAfter: 1), status(429, retryAfter: 1)],
      );
      final outcome = await client.search('زكاة');
      expect(
        (outcome as BookSearchFailure).problem,
        BookSearchProblem.tooManyRequests,
      );
      expect(server.requests, hasLength(2), reason: 'one retry, not a loop');
    });

    test('429 without Retry-After is not retried blind', () async {
      final client = clientWith(answers: [status(429), ok(successBody)]);
      final outcome = await client.search('زكاة');
      expect(
        (outcome as BookSearchFailure).problem,
        BookSearchProblem.tooManyRequests,
      );
      expect(server.requests, hasLength(1));
    });

    test('a Retry-After longer than the cap is not waited out', () async {
      final client = clientWith(answers: [status(429, retryAfter: 600)]);
      final outcome = await client.search('زكاة');
      expect(
        (outcome as BookSearchFailure).problem,
        BookSearchProblem.tooManyRequests,
      );
      expect(server.waits, isEmpty);
    });

    test('503 says the service is not available', () async {
      final client = clientWith(answers: [status(503)]);
      final outcome = await client.search('زكاة');
      expect(
        (outcome as BookSearchFailure).problem,
        BookSearchProblem.serviceUnavailable,
      );
    });

    test('400 says the request was not right', () async {
      final client = clientWith(answers: [status(400)]);
      final outcome = await client.search('زكاة');
      expect(
        (outcome as BookSearchFailure).problem,
        BookSearchProblem.badRequest,
      );
    });

    test('500 and a timeout both read as a failed connection', () async {
      for (final failure in <Object>[status(500), Exception('timeout')]) {
        final client = clientWith(answers: [failure]);
        final outcome = await client.search('زكاة');
        expect(
          (outcome as BookSearchFailure).problem,
          BookSearchProblem.network,
        );
      }
    });

    test(
      'a body that is not the contract is a bad response, not "nothing"',
      () async {
        for (final body in <String>['not json', '[]', '{"results":"x"}']) {
          final client = clientWith(answers: [ok(body)]);
          final outcome = await client.search('زكاة');
          expect(
            (outcome as BookSearchFailure).problem,
            BookSearchProblem.badResponse,
            reason: body,
          );
        }
      },
    );

    test('no failure message ever reads as "no results"', () {
      for (final problem in BookSearchProblem.values) {
        expect(problem.messageAr, isNot(contains('مفيش نتايج')));
        expect(problem.messageAr, isNot(contains('مفيش نتائج')));
        expect(problem.messageAr, isNotEmpty);
      }
    });
  });

  group('the highlight', () {
    test('marks the matched words and leaves the text untouched', () {
      final spans = highlightedSpans(
        'زكاة الذهب في البيت',
        ['ذهب'],
        style: const TextStyle(),
        highlight: const TextStyle(fontWeight: FontWeight.bold),
      );
      final marked = spans
          .where((span) => span.style?.fontWeight == FontWeight.bold)
          .map((span) => span.text)
          .toList();
      expect(marked, ['ذهب']);
      expect(spans.map((span) => span.text).join(), 'زكاة الذهب في البيت');
    });

    test('longest term wins, and an absent term leaves the text plain', () {
      final spans = highlightedSpans(
        'الذهب والفضة',
        ['ذهب', 'الذهب', 'فضة'],
        style: const TextStyle(),
        highlight: const TextStyle(fontWeight: FontWeight.bold),
      );
      expect(spans.map((span) => span.text).join(), 'الذهب والفضة');
      final marked = spans
          .where((span) => span.style?.fontWeight == FontWeight.bold)
          .map((span) => span.text)
          .toList();
      expect(marked, ['الذهب', 'فضة']);

      final plain = highlightedSpans(
        'نص',
        const <String>[],
        style: const TextStyle(),
        highlight: const TextStyle(),
      );
      expect(plain, hasLength(1));
      expect(plain.single.text, 'نص');
    });
  });

  test('the decoded answer round-trips through json', () {
    final decoded = jsonDecode(successBody) as Map<String, Object?>;
    final answer = BookSearchAnswer.fromJson(decoded);
    expect(answer, isNotNull);
    expect(answer!.results.single.page, '1209');
  });
}
