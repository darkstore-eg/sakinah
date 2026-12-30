// Client for the answer proxy. The app never holds a model key: it sends the
// question plus the passages its own local search found, and the proxy answers.
//
// NOT COMPILED HERE (no Dart SDK in the environment this was written in); day 1
// in CI covers it together with book_search.dart.

import 'dart:convert';
import 'dart:io';

class AnswerSource {
  AnswerSource({required this.book, required this.author, required this.page, this.categoryLabel});
  final String book;
  final String author;
  final String page;
  final String? categoryLabel;

  factory AnswerSource.fromJson(Map<String, dynamic> j) => AnswerSource(
        book: (j['book'] ?? '') as String,
        author: (j['author'] ?? '') as String,
        page: (j['page'] ?? '') as String,
        categoryLabel: j['category_label'] as String?,
      );
}

class AnswerResult {
  AnswerResult({
    required this.answer,
    required this.sources,
    required this.confidence,
    required this.message,
    required this.kind,
  });

  /// Empty when there is no answer; show [message] instead.
  final String answer;
  final List<AnswerSource> sources;
  final double confidence;
  final String message;

  /// answered | insufficient | personal | error
  final String kind;

  bool get hasAnswer => answer.isNotEmpty;
}

class AnswerClient {
  AnswerClient({required this.baseUrl, required this.token, this.timeout = const Duration(seconds: 20)});

  final String baseUrl; // e.g. https://sakinah-answer.xxx.workers.dev
  final String token;
  final Duration timeout;

  Future<AnswerResult> ask(String question, List<Map<String, dynamic>> passages) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri.parse('$baseUrl/answer');
      final req = await client.postUrl(uri).timeout(timeout);
      req.headers.set('content-type', 'application/json; charset=utf-8');
      req.headers.set('x-app-token', token);
      req.add(utf8.encode(jsonEncode({'question': question, 'passages': passages})));
      final resp = await req.close().timeout(timeout);
      final body = await resp.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;

      if (resp.statusCode == 429) {
        return AnswerResult(answer: '', sources: const [], confidence: 0,
            message: (data['message'] ?? 'وصلت حد الأسئلة النهاردة، جرّب بكرة') as String, kind: 'error');
      }
      if (resp.statusCode != 200) {
        return AnswerResult(answer: '', sources: const [], confidence: 0,
            message: (data['message'] ?? 'الخدمة مش متاحة دلوقتي، جرّب تاني') as String, kind: 'error');
      }
      final sources = ((data['sources'] as List?) ?? const [])
          .map((e) => AnswerSource.fromJson(e as Map<String, dynamic>))
          .toList();
      final answer = (data['answer'] ?? '') as String;
      if (answer.isEmpty) {
        final kind = (data['personal'] == true) ? 'personal' : 'insufficient';
        return AnswerResult(answer: '', sources: sources, confidence: 0,
            message: (data['message'] ?? 'مالقيتش نص في الكتب المتاحة') as String, kind: kind);
      }
      return AnswerResult(
        answer: answer,
        sources: sources,
        confidence: ((data['confidence'] ?? 0) as num).toDouble(),
        message: '',
        kind: 'answered',
      );
    } on SocketException {
      return AnswerResult(answer: '', sources: const [], confidence: 0,
          message: 'محتاج نت عشان تجيب الجواب', kind: 'error');
    } catch (_) {
      return AnswerResult(answer: '', sources: const [], confidence: 0,
          message: 'الخدمة مش متاحة دلوقتي، جرّب تاني', kind: 'error');
    } finally {
      client.close(force: true);
    }
  }
}
