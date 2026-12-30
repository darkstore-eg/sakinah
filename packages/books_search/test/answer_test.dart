import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_books_search/sakina_books_search.dart';

const String answeredBody = '''
{"answer":"الذهب تجب فيه الزكاة اذا بلغ النصاب [1].",
 "sources":[{"book":"الروض المربع","author":"البُهوتي","page":"150","category_label":"فقه"}],
 "confidence":0.72,"dropped_sentences":[],
 "disclaimer":"ده بحث في كتب، مش فتوى."}
''';

const String insufficientBody = '''
{"answer":"","insufficient":true,"message":"مالقيتش نص في الكتب المتاحة يجاوب السؤال ده.",
 "sources":[],"confidence":0,"disclaimer":"ده بحث في كتب، مش فتوى."}
''';

const String personalBody = '''
{"answer":"","personal":true,"message":"السؤال ده حكم شخصي. دار الإفتاء: 107.",
 "sources":[],"confidence":0}
''';

final class _Recorder {
  _Recorder(this.answers);
  final List<Object> answers;
  final List<Map<String, String>> headers = <Map<String, String>>[];
  final List<String> bodies = <String>[];

  Future<AnswerHttpAnswer> post(
    Uri url,
    Map<String, String> headers,
    String body,
    Duration timeout,
  ) async {
    this.headers.add(headers);
    bodies.add(body);
    final next = answers.isEmpty ? answers.last : answers.removeAt(0);
    if (next is AnswerHttpAnswer) return next;
    throw next;
  }
}

AnswerHttpAnswer ok(String body) =>
    AnswerHttpAnswer(statusCode: 200, body: body);
AnswerHttpAnswer status(int code) =>
    AnswerHttpAnswer(statusCode: code, body: '{"error":"x"}');

void main() {
  late _Recorder rec;

  AnswerClient clientWith(List<Object> answers) {
    rec = _Recorder(<Object>[...answers]);
    return AnswerClient(
      baseUrl: 'https://answer.example.org/',
      token: 'tok',
      httpPost: rec.post,
    );
  }

  test('posts the question and the passages with the app token', () async {
    final client = clientWith([ok(answeredBody)]);
    final result = await client.ask(
      'زكاة الدهب',
      passages: [
        {
          'n': 1,
          'book': 'الروض المربع',
          'author': 'البُهوتي',
          'page': '150',
          'text': 'نص',
        },
      ],
    );
    expect(result.kind, AnswerKind.answered);
    expect(result.answer, contains('النصاب'));
    expect(result.sources.single.book, 'الروض المربع');
    expect(result.sources.single.page, '150');
    expect(rec.headers.single['x-app-token'], 'tok');
    expect(rec.headers.single['user-agent'], contains('sakina-app'));
    final sent = jsonDecode(rec.bodies.single) as Map<String, Object?>;
    expect(sent['question'], 'زكاة الدهب');
    expect((sent['passages']! as List), hasLength(1));
  });

  test(
    'insufficient says the books had nothing, not that there is no ruling',
    () async {
      final client = clientWith([ok(insufficientBody)]);
      final result = await client.ask('سؤال');
      expect(result.kind, AnswerKind.insufficient);
      expect(result.message, contains('مالقيتش نص'));
      expect(result.message, isNot(contains('مفيش نتايج')));
      expect(result.hasAnswer, isFalse);
    },
  );

  test(
    'a personal ruling question sends the reader to people who give one',
    () async {
      final client = clientWith([ok(personalBody)]);
      final result = await client.ask('ينفع افطر؟');
      expect(result.kind, AnswerKind.personal);
      expect(result.message, contains('107'));
    },
  );

  test('the failure codes each say their own thing', () async {
    final cases = <int, String>{
      401: 'الخدمة مش متاحة',
      429: 'جرّب بكرة',
      502: 'جرّب تاني',
      500: 'جرّب تاني',
    };
    for (final entry in cases.entries) {
      final client = clientWith([status(entry.key)]);
      final result = await client.ask('سؤال');
      expect(result.kind, AnswerKind.error, reason: '${entry.key}');
      expect(result.message, contains(entry.value), reason: '${entry.key}');
      expect(result.message, isNot(contains('مفيش نتايج')));
    }
  });

  test('a thrown request reads as no connection', () async {
    final client = clientWith([Exception('socket')]);
    final result = await client.ask('سؤال');
    expect(result.kind, AnswerKind.error);
    expect(result.message, contains('محتاج نت'));
  });

  test('a long question is cut to 200 before it is sent', () async {
    final client = clientWith([ok(answeredBody)]);
    await client.ask('ا' * 260);
    final sent = jsonDecode(rec.bodies.single) as Map<String, Object?>;
    expect((sent['question']! as String).length, 200);
  });

  test('an empty question never leaves the phone', () async {
    final client = clientWith([ok(answeredBody)]);
    final result = await client.ask('   ');
    expect(result.kind, AnswerKind.error);
    expect(rec.bodies, isEmpty);
  });

  test(
    'a body that is not the contract is an error, not an empty answer',
    () async {
      final client = clientWith([ok('not json')]);
      final result = await client.ask('سؤال');
      expect(result.kind, AnswerKind.error);
    },
  );

  group('the asker', () {
    test('passes the local passages and keeps them for the fallback', () async {
      final client = clientWith([Exception('offline')]);
      final asker = BooksAsker(
        search: (q) => const [
          BookHit(
            book: 'الأذكار',
            author: 'النووي',
            page: '177',
            snippet: 'نص',
          ),
        ],
        answer: client,
      );
      final outcome = await asker.ask('اذكار الصباح');
      expect(outcome.answerUnavailable, isTrue);
      expect(outcome.passages, hasLength(1));
      final sent = jsonDecode(rec.bodies.single) as Map<String, Object?>;
      expect(
        (sent['passages']! as List).single,
        containsPair('book', 'الأذكار'),
      );
    });

    test(
      'a broken index is said out loud, not shown as an empty library',
      () async {
        final client = clientWith([ok(answeredBody)]);
        final asker = BooksAsker(
          search: (q) => throw StateError('no index'),
          answer: client,
        );
        final outcome = await asker.ask('سؤال');
        expect(outcome.result.kind, AnswerKind.error);
        expect(outcome.result.message, contains('الفهرس'));
      },
    );
  });
}
