import 'dart:convert';

import 'answer_models.dart';

/// One HTTP answer from the answer service.
final class AnswerHttpAnswer {
  const AnswerHttpAnswer({required this.statusCode, required this.body});
  final int statusCode;
  final String body;
}

/// Posts one JSON body and returns the status and the body. The app supplies
/// the real one; tests supply a fake, so no test opens a socket.
typedef AnswerHttpPost = Future<AnswerHttpAnswer> Function(
  Uri url,
  Map<String, String> headers,
  String body,
  Duration timeout,
);

/// The client for the answer service: one question in, one answer with its
/// sources out.
///
/// The service answers from the passages it is given, so [ask] sends the
/// question and whatever passages the caller found. With none, the service
/// says it found no text, and the screen says exactly that — it never
/// presents an empty answer as a ruling.
///
/// The User-Agent is set on purpose: the service sits behind Cloudflare,
/// which answers a request from an unfamiliar client with a 403 (error 1010)
/// before it ever reaches the worker.
final class AnswerClient {
  AnswerClient({
    required this.baseUrl,
    required this.token,
    required this.httpPost,
    this.timeout = const Duration(seconds: 20),
    this.userAgent = 'sakina-app/1.1.0 (flutter; android)',
  });

  /// The service root, e.g. `https://sakinah-answer.example.workers.dev`.
  final String baseUrl;

  /// The app's client token. It is meant to live in the build: it identifies
  /// the app, and it is not a model key — the model key stays in the service.
  final String token;

  final AnswerHttpPost httpPost;

  /// Twenty seconds, the contract's timeout for `/answer`: the model answers,
  /// so this is longer than a search.
  final Duration timeout;

  final String userAgent;

  /// The longest question the service accepts.
  static const int maxQuestionLength = 200;

  bool get isConfigured => baseUrl.trim().isNotEmpty && token.trim().isNotEmpty;

  Future<AnswerResult> ask(
    String question, {
    List<Map<String, Object?>> passages = const <Map<String, Object?>>[],
  }) async {
    if (!isConfigured) {
      return const AnswerResult.error('البحث في الكتب مش متاح في النسخة دي');
    }
    final text = question.trim();
    if (text.isEmpty) {
      return const AnswerResult.error('اكتب سؤالك الأول، وبعدها دوّر.');
    }
    final clipped = text.length > maxQuestionLength
        ? text.substring(0, maxQuestionLength).trim()
        : text;
    final uri = Uri.parse(
      '${baseUrl.trim().replaceAll(RegExp(r'/+$'), '')}/answer',
    );
    final AnswerHttpAnswer response;
    try {
      response = await httpPost(
        uri,
        <String, String>{
          'content-type': 'application/json; charset=utf-8',
          'x-app-token': token,
          'user-agent': userAgent,
          'accept': 'application/json',
        },
        jsonEncode(<String, Object?>{
          'question': clipped,
          'passages': passages.take(8).toList(),
        }),
        timeout,
      );
    } on Object {
      return const AnswerResult.error('محتاج نت عشان تجيب الجواب');
    }
    return _read(response);
  }

  AnswerResult _read(AnswerHttpAnswer response) {
    switch (response.statusCode) {
      case 200:
        final Object? decoded;
        try {
          decoded = jsonDecode(response.body);
        } on FormatException {
          return const AnswerResult.error('مش فاهمين رد الخدمة، جرّب تاني');
        }
        if (decoded is! Map) {
          return const AnswerResult.error('مش فاهمين رد الخدمة، جرّب تاني');
        }
        final json = decoded.cast<String, Object?>();
        final sources = <AnswerSource>[
          for (final item in (json['sources'] as List? ?? const <Object?>[]))
            if (item is Map)
              AnswerSource.fromJson(item.cast<String, Object?>()),
        ];
        final answer = json['answer'] is String
            ? json['answer']! as String
            : '';
        final message = json['message'] is String
            ? json['message']! as String
            : '';
        final disclaimer = json['disclaimer'] is String
            ? json['disclaimer']! as String
            : '';
        final confidence = json['confidence'];
        if (answer.trim().isEmpty) {
          final kind = json['personal'] == true
              ? AnswerKind.personal
              : AnswerKind.insufficient;
          return AnswerResult(
            kind: kind,
            sources: sources,
            message: message,
            disclaimer: disclaimer,
          );
        }
        return AnswerResult(
          kind: AnswerKind.answered,
          answer: answer,
          sources: sources,
          confidence: confidence is num ? confidence.toDouble() : 0,
          message: message,
          disclaimer: disclaimer,
        );
      case 401:
        // A token problem is ours, not the reader's: say the service is
        // unavailable, never "wrong password".
        return const AnswerResult.error('الخدمة مش متاحة دلوقتي');
      case 429:
        return const AnswerResult.error('وصلت حد الأسئلة النهاردة، جرّب بكرة');
      case 502:
      case 503:
        return const AnswerResult.error('الخدمة مش متاحة دلوقتي، جرّب تاني');
      default:
        return const AnswerResult.error('الخدمة مش متاحة دلوقتي، جرّب تاني');
    }
  }
}
