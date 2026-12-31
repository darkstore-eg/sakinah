import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// One sura's audio inside one recitation.
@immutable
class SurahAudio {
  const SurahAudio({
    required this.surah,
    required this.url,
    required this.duration,
  });

  final int surah;

  /// The direct MP3 URL the player streams and the downloader fetches.
  final String url;

  /// The catalogue's own duration, or [Duration.zero] when it did not say.
  final Duration duration;
}

/// Raised when the catalogue cannot be read, or does not carry what was
/// asked for. The screens turn this into a line of text, never a crash.
class RecitationUnavailable implements Exception {
  RecitationUnavailable(this.message, {this.offline = false});

  final String message;

  /// True when the catalogue could not be reached at all, as opposed to
  /// answering without what was asked for. The player uses it to tell the
  /// reader "no connection" instead of a catalogue-shaped message.
  final bool offline;

  @override
  String toString() => message;
}

/// Where the audio facts come from: the file behind a sura, and how many
/// bytes it is. Abstract so tests never touch the network.
abstract class RecitationCatalogue {
  /// Every sura of one recitation, in mushaf order. Throws
  /// [RecitationUnavailable] when the catalogue cannot be reached.
  Future<List<SurahAudio>> surahs(String recitationCode);

  /// The size of [url] in bytes, or null when the host does not say.
  Future<int?> sizeOf(String url);
}

/// The real catalogue: MP3Quran's public v4 API.
///
/// The API is free, read-only and keyless. One request per recitation gives
/// the server and the file-name pattern, a second gives the durations; the
/// two are cached in memory for the life of the app so opening the sura list
/// again costs nothing.
class HttpRecitationCatalogue implements RecitationCatalogue {
  HttpRecitationCatalogue({
    HttpClient? http,
    this.baseUrl = 'https://api.mp3quran.net',
  }) : _http = http ?? HttpClient();

  final HttpClient _http;
  final String baseUrl;

  static const Duration _timeout = Duration(seconds: 15);

  final Map<String, List<SurahAudio>> _surahs = {};
  final Map<String, Future<List<SurahAudio>>> _inFlight = {};
  final Map<String, int?> _sizes = {};

  @override
  Future<List<SurahAudio>> surahs(String recitationCode) {
    final cached = _surahs[recitationCode];
    if (cached != null) return Future.value(cached);
    final pending = _inFlight[recitationCode];
    if (pending != null) return pending;
    final request = _load(recitationCode);
    _inFlight[recitationCode] = request;
    return request.whenComplete(() => _inFlight.remove(recitationCode));
  }

  Future<List<SurahAudio>> _load(String recitationCode) async {
    final detail = await _get('/v4/recitations/$recitationCode');
    // Durations are a second request and a second failure mode: a sura list
    // without them still plays, so a miss here degrades instead of throwing.
    Map<String, dynamic>? durations;
    try {
      durations = await _get('/v4/recitations/$recitationCode/surahs');
    } on Object {
      durations = null;
    }
    final surahs = parseSurahs(recitation: detail, surahs: durations);
    _surahs[recitationCode] = surahs;
    return surahs;
  }

  @override
  Future<int?> sizeOf(String url) async {
    if (_sizes.containsKey(url)) return _sizes[url];
    int? size;
    try {
      final request = await _http.headUrl(Uri.parse(url)).timeout(_timeout);
      final response = await request.close().timeout(_timeout);
      await response.drain<void>();
      if (response.statusCode == 200 && response.contentLength > 0) {
        size = response.contentLength;
      }
    } on Object {
      size = null;
    }
    _sizes[url] = size;
    return size;
  }

  Future<Map<String, dynamic>> _get(String path) async {
    try {
      final request = await _http.getUrl(Uri.parse('$baseUrl$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != 200) {
        throw RecitationUnavailable(
          'خدمة التلاوات ردّت بحالة ${response.statusCode}',
        );
      }
      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw RecitationUnavailable('رد غير متوقع من خدمة التلاوات');
      }
      return decoded;
    } on RecitationUnavailable {
      rethrow;
    } on Object {
      throw RecitationUnavailable('مفيش اتصال بخدمة التلاوات', offline: true);
    }
  }
}

/// The URL of one sura's file, from the catalogue's base and name pattern.
///
/// The catalogue writes the pattern as a format string (`{surah:03d}.mp3`).
/// Only the placeholders MP3Quran actually uses are understood; anything
/// else is taken literally, so a new pattern shows up as a 404 rather than a
/// silently wrong URL.
String surahUrl(String base, String pattern, int surah) {
  final name = pattern
      .replaceAll('{surah:03d}', surah.toString().padLeft(3, '0'))
      .replaceAll('{surah:02d}', surah.toString().padLeft(2, '0'))
      .replaceAll('{surah}', '$surah');
  return base.endsWith('/') ? '$base$name' : '$base/$name';
}

/// Reads the catalogue's two responses into the 114 suras this section plays.
///
/// [recitation] is `/v4/recitations/{code}`: it carries the server and the
/// file-name pattern. [surahs] is `/v4/recitations/{code}/surahs`: it carries
/// the durations, and may be null when that request failed. Throws
/// [RecitationUnavailable] when the recitation response has no audio block.
List<SurahAudio> parseSurahs({
  required Map<String, dynamic> recitation,
  Map<String, dynamic>? surahs,
}) {
  final data = recitation['data'];
  if (data is! Map<String, dynamic>) {
    throw RecitationUnavailable('رد غير متوقع من خدمة التلاوات');
  }
  final audio = data['audio'];
  final base = audio is Map<String, dynamic> ? audio['base'] : null;
  final files = audio is Map<String, dynamic> ? audio['files'] : null;
  final pattern = files is Map<String, dynamic> ? files['original'] : null;
  if (base is! String || pattern is! String) {
    throw RecitationUnavailable('مفيش ملفات صوتية للتلاوة دي');
  }

  final durations = <int, Duration>{};
  final rows = surahs?['data'];
  if (rows is List) {
    for (final row in rows) {
      if (row is! Map<String, dynamic>) continue;
      final surah = row['surah'];
      final ms = row['duration_ms'];
      if (surah is int && ms is int && ms > 0) {
        durations[surah] = Duration(milliseconds: ms);
      }
    }
  }

  return <SurahAudio>[
    for (var surah = 1; surah <= 114; surah++)
      SurahAudio(
        surah: surah,
        url: surahUrl(base, pattern, surah),
        duration: durations[surah] ?? Duration.zero,
      ),
  ];
}
