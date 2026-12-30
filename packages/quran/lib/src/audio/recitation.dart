import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Recitation audio for the Quran section, from the MP3Quran v4 API.
///
/// The API is free, read-only and keyless, and it publishes ayah timings in
/// milliseconds for every recitation, which is what lets the reader follow
/// the audio ayah by ayah instead of only playing a file.
///
/// Nothing here starts on its own: the controller only acts when the reader
/// asks it to, and every failure is a state the reader can show, never an
/// exception out of a build.

/// One reciter as the catalogue names them. [code] is the stable handle;
/// the numeric id is never stored.
class Reciter {
  const Reciter({
    required this.code,
    required this.nameAr,
    required this.nameLatin,
    required this.recitationCode,
    required this.style,
    required this.hasAyahTimings,
    required this.complete,
  });

  final String code;
  final String nameAr;
  final String nameLatin;

  /// The recitation we use for this reciter, e.g. `mahmoud-husary/r1`.
  final String recitationCode;

  /// `murattal`, `mujawwad`, `muallim` …
  final String style;
  final bool hasAyahTimings;

  /// Whether every sura is present in this recitation.
  final bool complete;

  String get label => nameAr.isEmpty ? nameLatin : nameAr;
}

/// One sura's audio file in a recitation.
class SurahAudio {
  const SurahAudio({
    required this.surah,
    required this.url,
    required this.duration,
    required this.hasTimings,
  });

  final int surah;
  final String url;
  final Duration duration;
  final bool hasTimings;
}

/// When one ayah is heard, in milliseconds from the start of the file.
class AyahTiming {
  const AyahTiming({
    required this.ayah,
    required this.start,
    required this.end,
  });
  final int ayah;
  final int start;
  final int end;

  Duration get startDuration => Duration(milliseconds: start);
  Duration get endDuration => Duration(milliseconds: end);
}

/// The ayah being heard at [position], or null when it falls outside every
/// timing (a gap between ayat, or the lead-in before the first ayah).
AyahTiming? timingAt(List<AyahTiming> timings, Duration position) {
  final ms = position.inMilliseconds;
  for (final timing in timings) {
    if (ms >= timing.start && ms < timing.end) return timing;
  }
  return null;
}

/// The ayah to show when the player sits between two ayat: the last one that
/// has already started. Used to keep the highlight steady in the small gaps
/// the timings leave between ayat.
AyahTiming? timingBefore(List<AyahTiming> timings, Duration position) {
  final ms = position.inMilliseconds;
  AyahTiming? found;
  for (final timing in timings) {
    if (timing.start <= ms) {
      found = timing;
    } else {
      break;
    }
  }
  return found;
}

/// What the API returned for one surah: the file and, when the recitation has
/// them, the ayah timings.
class SurahRecording {
  const SurahRecording({
    required this.audio,
    required this.timings,
    required this.timingsComplete,
  });

  final SurahAudio audio;

  /// Empty when the recitation has no ayah timings for this sura.
  final List<AyahTiming> timings;
  final bool timingsComplete;

  bool get hasTimings => timings.isNotEmpty;
}

/// Raised when the catalogue cannot be read. The reader turns this into a
/// line of text, never into a broken screen.
class RecitationException implements Exception {
  RecitationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Reads the MP3Quran catalogue. Abstract so tests never touch the network.
abstract class Mp3QuranClient {
  /// The recitations the app offers, in the order they are shown.
  Future<List<Reciter>> reciters();

  /// The audio file and ayah timings of one sura in one recitation.
  Future<SurahRecording> recording(String recitationCode, int surah);
}

/// The real client: plain HTTPS GETs against api.mp3quran.net, JSON in, model
/// out. No caching beyond the app's own memory of what it already fetched.
class HttpMp3QuranClient implements Mp3QuranClient {
  HttpMp3QuranClient({
    HttpClient? http,
    this.baseUrl = 'https://api.mp3quran.net',
  }) : _http = http ?? HttpClient();

  final HttpClient _http;
  final String baseUrl;

  static const Duration _timeout = Duration(seconds: 12);

  /// The recitations the app ships. Murattal, Hafs, complete, and each one
  /// has ayah timings, checked against the catalogue when this list was
  /// written. Kept here rather than fetched so the picker opens instantly and
  /// does not depend on the network.
  static const List<Reciter> shipped = [
    Reciter(
      code: 'mahmoud-husary',
      nameAr: 'محمود خليل الحصري',
      nameLatin: 'Mahmoud Khalil Al-Hussary',
      recitationCode: 'mahmoud-husary/r1',
      style: 'murattal',
      hasAyahTimings: true,
      complete: true,
    ),
    Reciter(
      code: 'muhammad-minshawi',
      nameAr: 'محمد صديق المنشاوي',
      nameLatin: 'Muhammad Siddiq Al-Minshawi',
      recitationCode: 'muhammad-minshawi/r1',
      style: 'murattal',
      hasAyahTimings: true,
      complete: true,
    ),
    Reciter(
      code: 'abdulbasit-abdulsamad',
      nameAr: 'عبدالباسط عبدالصمد',
      nameLatin: 'Abdul Basit Abdus-Samad',
      recitationCode: 'abdulbasit-abdulsamad/r3',
      style: 'murattal',
      hasAyahTimings: true,
      complete: true,
    ),
    Reciter(
      code: 'abdulrahman-sudais',
      nameAr: 'عبدالرحمن السديس',
      nameLatin: 'Abdur-Rahman As-Sudais',
      recitationCode: 'abdulrahman-sudais/r1',
      style: 'murattal',
      hasAyahTimings: true,
      complete: true,
    ),
    Reciter(
      code: 'abubakr-shatri',
      nameAr: 'أبو بكر الشاطري',
      nameLatin: 'Abu Bakr Ash-Shatri',
      recitationCode: 'abubakr-shatri/r1',
      style: 'murattal',
      hasAyahTimings: true,
      complete: true,
    ),
    Reciter(
      code: 'mishary-alafasy',
      nameAr: 'مشاري العفاسي',
      nameLatin: 'Mishary Alafasy',
      recitationCode: 'mishary-alafasy/r1',
      style: 'murattal',
      hasAyahTimings: true,
      complete: true,
    ),
  ];

  @override
  Future<List<Reciter>> reciters() async => shipped;

  @override
  Future<SurahRecording> recording(String recitationCode, int surah) async {
    final surahJson = await _get(
      '/v4/recitations/$recitationCode/surahs/$surah',
    );
    final audio = parseSurahAudio(surahJson, surah);

    // Timings are an extra request and an extra failure mode: a recitation
    // without them still plays, so a miss here degrades instead of throwing.
    List<AyahTiming> timings = const [];
    var complete = false;
    try {
      final timingsJson = await _get(
        '/v4/recitations/$recitationCode/surahs/$surah/ayah-timings',
      );
      final parsed = parseAyahTimings(timingsJson);
      timings = parsed.timings;
      complete = parsed.complete;
    } on Object {
      timings = const [];
    }
    return SurahRecording(
      audio: audio,
      timings: timings,
      timingsComplete: complete,
    );
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      final request = await _http.getUrl(uri).timeout(_timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != 200) {
        throw RecitationException(
          'خدمة التلاوات ردّت بحالة ${response.statusCode}',
        );
      }
      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw RecitationException('رد غير متوقع من خدمة التلاوات');
      }
      return decoded;
    } on RecitationException {
      rethrow;
    } on Object {
      throw RecitationException('مفيش اتصال بخدمة التلاوات');
    }
  }
}

SurahAudio parseSurahAudio(Map<String, dynamic> json, int surah) {
  final data = json['data'];
  if (data is! Map<String, dynamic>) {
    throw RecitationException('رد غير متوقع من خدمة التلاوات');
  }
  final files = data['files'];
  final original = files is Map<String, dynamic> ? files['original'] : null;
  final url = original is Map<String, dynamic> ? original['url'] : null;
  if (url is! String || url.isEmpty) {
    throw RecitationException('مفيش ملف صوتي للسورة $surah');
  }
  final durationMs = data['duration_ms'];
  final timings = data['timings'];
  return SurahAudio(
    surah: surah,
    url: url,
    duration: Duration(milliseconds: durationMs is int ? durationMs : 0),
    hasTimings: timings is List && timings.contains('ayah'),
  );
}

({List<AyahTiming> timings, bool complete}) parseAyahTimings(
  Map<String, dynamic> json,
) {
  final data = json['data'];
  if (data is! Map<String, dynamic>) {
    return (timings: const <AyahTiming>[], complete: false);
  }
  final ayahs = data['ayahs'];
  if (ayahs is! List) {
    return (timings: const <AyahTiming>[], complete: false);
  }
  final timings = <AyahTiming>[];
  for (final entry in ayahs) {
    if (entry is! List || entry.length < 3) continue;
    final ayah = entry[0];
    final start = entry[1];
    final end = entry[2];
    if (ayah is! int || start is! int || end is! int) continue;
    // Some recitations carry a leading entry numbered 0 for the basmala that
    // plays before ayah 1. It is audio, not a verse: keeping it would put the
    // highlight on "ayah 0" for the opening seconds.
    if (ayah < 1) continue;
    timings.add(AyahTiming(ayah: ayah, start: start, end: end));
  }
  return (timings: timings, complete: data['complete'] == true);
}

/// Plays one audio stream. Abstract so the controller can be tested without a
/// device, and so a platform without an audio plugin can pass a player that
/// reports itself unavailable.
abstract class RecitationPlayer {
  /// Load [url] and position at [startAt], without starting playback.
  Future<void> load(String url, {Duration startAt = Duration.zero});
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);

  /// The playhead, as the platform reports it.
  Stream<Duration> get positionStream;

  /// True while audio is actually playing.
  Stream<bool> get playingStream;

  /// Fires when the file reaches its end.
  Stream<void> get completedStream;

  Future<void> dispose();
}

enum RecitationStatus { idle, loading, playing, paused, error }

/// What the reader needs to draw the play bar and the highlight.
@immutable
class RecitationState {
  const RecitationState({
    this.status = RecitationStatus.idle,
    this.reciter,
    this.surah,
    this.ayah,
    this.position = Duration.zero,
    this.message,
    this.synced = false,
  });

  final RecitationStatus status;
  final Reciter? reciter;
  final int? surah;

  /// The ayah being heard, when the recitation has timings for this sura.
  final int? ayah;
  final Duration position;

  /// A line for the reader when something did not work, or when the audio
  /// plays without sync. Null when everything is fine.
  final String? message;

  /// Whether the highlight is following real timings.
  final bool synced;

  bool get isPlaying => status == RecitationStatus.playing;
  bool get isBusy => status == RecitationStatus.loading;

  RecitationState copyWith({
    RecitationStatus? status,
    Reciter? reciter,
    int? surah,
    int? ayah,
    Duration? position,
    String? message,
    bool? synced,
    bool clearMessage = false,
    bool clearAyah = false,
  }) => RecitationState(
    status: status ?? this.status,
    reciter: reciter ?? this.reciter,
    surah: surah ?? this.surah,
    ayah: clearAyah ? null : (ayah ?? this.ayah),
    position: position ?? this.position,
    message: clearMessage ? null : (message ?? this.message),
    synced: synced ?? this.synced,
  );
}

/// Drives one recitation: which sura, which ayah, and where the playhead is.
///
/// The audio file is per sura, so playback runs through the sura and the
/// reader follows it ayah by ayah; asking for an ayah seeks inside that same
/// file instead of loading anything new.
class RecitationController extends ChangeNotifier {
  RecitationController({
    required Mp3QuranClient client,
    required RecitationPlayer player,
    Reciter? reciter,
  }) : _client = client,
       _player = player,
       _reciter = reciter {
    _positionSub = _player.positionStream.listen(_onPosition);
    _playingSub = _player.playingStream.listen((playing) {
      if (!playing && state.status == RecitationStatus.playing) {
        _set(state.copyWith(status: RecitationStatus.paused));
      }
    });
    _completedSub = _player.completedStream.listen((_) {
      _set(
        state.copyWith(
          status: RecitationStatus.paused,
          position: Duration.zero,
          clearAyah: true,
          message: 'خلصت السورة',
        ),
      );
    });
  }

  final Mp3QuranClient _client;
  final RecitationPlayer _player;
  Reciter? _reciter;
  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<bool> _playingSub;
  late final StreamSubscription<void> _completedSub;

  RecitationState _state = const RecitationState();
  RecitationState get state => _state;

  String? _loadedUrl;
  int? _loadedSurah;
  List<AyahTiming> _timings = const [];

  Reciter? get reciter => _reciter;

  List<Reciter> get reciters => HttpMp3QuranClient.shipped;

  void selectReciter(Reciter reciter) {
    if (_reciter?.recitationCode == reciter.recitationCode) return;
    _reciter = reciter;
    // A different voice is a different file: stop, keep the position so the
    // next play starts from the same ayah.
    final keepAyah = _state.ayah;
    final surah = _state.surah;
    _loadedUrl = null;
    _loadedSurah = null;
    _timings = const [];
    _player.stop();
    _set(
      RecitationState(
        status: RecitationStatus.idle,
        reciter: reciter,
        surah: surah,
        ayah: keepAyah,
      ),
    );
  }

  /// Start (or resume) the recitation of [surah], from [ayah] when given.
  Future<void> play({required int surah, int? ayah}) async {
    final reciter = _reciter;
    if (reciter == null) {
      _set(
        _state.copyWith(
          status: RecitationStatus.error,
          message: 'اختار قارئ الأول',
        ),
      );
      return;
    }
    _set(
      _state.copyWith(
        status: RecitationStatus.loading,
        reciter: reciter,
        surah: surah,
        clearMessage: true,
      ),
    );
    try {
      if (_loadedUrl == null || _loadedSurah != surah) {
        final recording = await _client.recording(
          reciter.recitationCode,
          surah,
        );
        _timings = recording.timings;
        _loadedUrl = recording.audio.url;
        _loadedSurah = surah;
        final start = _startFor(ayah);
        await _player.load(recording.audio.url, startAt: start);
        _set(
          _state.copyWith(
            synced: _timings.isNotEmpty,
            message: _timings.isEmpty
                ? 'التلاوة دي مش فيها توقيتات، فهنشغّل الصوت من غير تتبع الآيات'
                : null,
          ),
        );
      } else if (ayah != null) {
        await _player.seek(_startFor(ayah));
      }
      await _player.play();
      _set(
        _state.copyWith(
          status: RecitationStatus.playing,
          ayah: ayah ?? _state.ayah,
        ),
      );
    } on RecitationException catch (error) {
      _loadedUrl = null;
      _loadedSurah = null;
      _timings = const [];
      _set(
        _state.copyWith(
          status: RecitationStatus.error,
          message: error.message,
          synced: false,
          clearAyah: true,
        ),
      );
    }
  }

  Duration _startFor(int? ayah) {
    if (ayah == null || _timings.isEmpty) return Duration.zero;
    for (final timing in _timings) {
      if (timing.ayah == ayah) return timing.startDuration;
    }
    return Duration.zero;
  }

  Future<void> pause() async {
    await _player.pause();
    if (_state.status == RecitationStatus.playing) {
      _set(_state.copyWith(status: RecitationStatus.paused));
    }
  }

  Future<void> stop() async {
    await _player.stop();
    _loadedUrl = null;
    _loadedSurah = null;
    _timings = const [];
    _set(const RecitationState().copyWith(reciter: _reciter));
  }

  /// Move the playhead to [ayah] of the loaded sura.
  Future<void> seekToAyah(int ayah) async {
    if (_timings.isEmpty) return;
    final timing = _timings.where((t) => t.ayah == ayah).firstOrNull;
    if (timing == null) return;
    await _player.seek(timing.startDuration);
    _set(_state.copyWith(ayah: ayah, position: timing.startDuration));
  }

  void _onPosition(Duration position) {
    final next = _timings.isEmpty
        ? null
        : (timingAt(_timings, position) ?? timingBefore(_timings, position))
              ?.ayah;
    final changed = next != _state.ayah;
    _set(
      _state.copyWith(position: position, ayah: changed ? next : _state.ayah),
    );
  }

  void _set(RecitationState next) {
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _positionSub.cancel();
    _playingSub.cancel();
    _completedSub.cancel();
    _player.dispose();
    super.dispose();
  }
}
