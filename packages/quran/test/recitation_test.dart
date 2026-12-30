import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_quran/quran.dart';

/// A client that answers from canned JSON, so the tests never touch the
/// network and the failure cases are as easy to set up as the happy one.
class _FakeClient implements Mp3QuranClient {
  _FakeClient({this.surahJson, this.timingsJson, this.fail = false});

  final Map<String, dynamic>? surahJson;
  final Map<String, dynamic>? timingsJson;
  final bool fail;
  final calls = <String>[];

  @override
  Future<List<Reciter>> reciters() async => HttpMp3QuranClient.shipped;

  @override
  Future<SurahRecording> recording(String recitationCode, int surah) async {
    calls.add('$recitationCode/$surah');
    if (fail) throw RecitationException('مفيش اتصال بخدمة التلاوات');
    final audio = parseSurahAudio(surahJson!, surah);
    final parsed = timingsJson == null
        ? (timings: const <AyahTiming>[], complete: false)
        : parseAyahTimings(timingsJson!);
    return SurahRecording(
      audio: audio,
      timings: parsed.timings,
      timingsComplete: parsed.complete,
    );
  }
}

class _FakePlayer implements RecitationPlayer {
  final positions = StreamController<Duration>.broadcast();
  final playing = StreamController<bool>.broadcast();
  final completed = StreamController<void>.broadcast();

  String? loadedUrl;
  Duration? loadedAt;
  final seeks = <Duration>[];
  bool playingNow = false;
  bool disposed = false;

  @override
  Future<void> load(String url, {Duration startAt = Duration.zero}) async {
    loadedUrl = url;
    loadedAt = startAt;
  }

  @override
  Future<void> play() async {
    playingNow = true;
    playing.add(true);
  }

  @override
  Future<void> pause() async {
    playingNow = false;
    playing.add(false);
  }

  @override
  Future<void> stop() async {
    playingNow = false;
  }

  @override
  Future<void> seek(Duration position) async {
    seeks.add(position);
  }

  @override
  Stream<Duration> get positionStream => positions.stream;

  @override
  Stream<bool> get playingStream => playing.stream;

  @override
  Stream<void> get completedStream => completed.stream;

  @override
  Future<void> dispose() async {
    disposed = true;
    await positions.close();
    await playing.close();
    await completed.close();
  }
}

Map<String, dynamic> _surahJson(int surah) => {
  'data': {
    'surah': surah,
    'duration_ms': 57000,
    'timings': ['ayah', 'word'],
    'files': {
      'original': {'url': 'https://server13.mp3quran.net/husr/001.mp3'},
    },
  },
};

/// The real shape of al-Fatiha's ayah timings from the API.
final _timingsJson = <String, dynamic>{
  'data': {
    'surah': 1,
    'complete': true,
    'ayahs': [
      [1, 6409, 12360],
      [2, 12361, 18030],
      [3, 18160, 22230],
      [4, 22660, 27090],
      [5, 27450, 33760],
      [6, 34270, 39130],
      [7, 39750, 53940],
    ],
  },
};

void main() {
  group('parsing the catalogue', () {
    test('a surah gives its file and duration', () {
      final audio = parseSurahAudio(_surahJson(1), 1);
      expect(audio.url, 'https://server13.mp3quran.net/husr/001.mp3');
      expect(audio.duration, const Duration(seconds: 57));
      expect(audio.hasTimings, isTrue);
    });

    test('a surah without an audio url is an error, not a crash', () {
      expect(
        () => parseSurahAudio({
          'data': {'surah': 1, 'files': <String, dynamic>{}},
        }, 1),
        throwsA(isA<RecitationException>()),
      );
    });

    test('ayah timings parse into start and end', () {
      final parsed = parseAyahTimings(_timingsJson);
      expect(parsed.timings, hasLength(7));
      expect(parsed.complete, isTrue);
      expect(parsed.timings.first.ayah, 1);
      expect(parsed.timings.first.start, 6409);
      expect(parsed.timings.last.end, 53940);
    });

    test('a leading basmala entry numbered 0 is not an ayah', () {
      // al-Kahf's real timings open with [0, 6409, 12580]: the basmala.
      final parsed = parseAyahTimings({
        'data': {
          'surah': 18,
          'complete': true,
          'ayahs': [
            [0, 6409, 12580],
            [1, 14590, 30425],
          ],
        },
      });
      expect(parsed.timings.map((t) => t.ayah), [1]);
      expect(parsed.timings.first.start, 14590);
    });

    test('a payload with no timings degrades to an empty list', () {
      final parsed = parseAyahTimings({
        'data': {'surah': 1, 'ayahs': null},
      });
      expect(parsed.timings, isEmpty);
      expect(parsed.complete, isFalse);
    });
  });

  group('position to ayah', () {
    final timings = parseAyahTimings(_timingsJson).timings;

    test('a position inside an ayah returns that ayah', () {
      expect(timingAt(timings, const Duration(milliseconds: 7000))?.ayah, 1);
      expect(timingAt(timings, const Duration(milliseconds: 20000))?.ayah, 3);
    });

    test('a gap between ayat keeps the last started ayah', () {
      // 22230..22660 is the gap after ayah 3.
      expect(timingAt(timings, const Duration(milliseconds: 22400)), isNull);
      expect(
        timingBefore(timings, const Duration(milliseconds: 22400))?.ayah,
        3,
      );
    });
  });

  group('the controller', () {
    test('plays the sura from the requested ayah', () async {
      final player = _FakePlayer();
      final client = _FakeClient(
        surahJson: _surahJson(1),
        timingsJson: _timingsJson,
      );
      final controller = RecitationController(
        client: client,
        player: player,
        reciter: HttpMp3QuranClient.shipped.first,
      );

      await controller.play(surah: 1, ayah: 3);

      expect(client.calls, ['mahmoud-husary/r1/1']);
      expect(player.loadedUrl, 'https://server13.mp3quran.net/husr/001.mp3');
      // Ayah 3 starts at 18160 ms.
      expect(player.loadedAt, const Duration(milliseconds: 18160));
      expect(controller.state.status, RecitationStatus.playing);
      expect(controller.state.synced, isTrue);
      controller.dispose();
    });

    test('the highlight follows the playhead', () async {
      final player = _FakePlayer();
      final controller = RecitationController(
        client: _FakeClient(
          surahJson: _surahJson(1),
          timingsJson: _timingsJson,
        ),
        player: player,
        reciter: HttpMp3QuranClient.shipped.first,
      );
      await controller.play(surah: 1, ayah: 1);

      player.positions.add(const Duration(milliseconds: 28000));
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.ayah, 5);

      player.positions.add(const Duration(milliseconds: 40000));
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.ayah, 7);
      controller.dispose();
    });

    test('the sura it fetches is the sura it was asked for', () async {
      final player = _FakePlayer();
      final client = _FakeClient(
        surahJson: _surahJson(18),
        timingsJson: _timingsJson,
      );
      final controller = RecitationController(
        client: client,
        player: player,
        reciter: HttpMp3QuranClient.shipped.first,
      );
      await controller.play(surah: 18, ayah: 1);
      expect(client.calls, ['mahmoud-husary/r1/18']);
      expect(controller.state.surah, 18);
      controller.dispose();
    });

    test(
      'a stale ayah from another sura is not used as a seek target',
      () async {
        final player = _FakePlayer();
        final client = _FakeClient(
          surahJson: _surahJson(18),
          timingsJson: _timingsJson,
        );
        final controller = RecitationController(
          client: client,
          player: player,
          reciter: HttpMp3QuranClient.shipped.first,
        );
        // Nothing loaded yet, so the reader passes no ayah and the file starts
        // at the beginning rather than at some other sura's verse number.
        await controller.play(surah: 18);
        expect(player.loadedAt, Duration.zero);
        controller.dispose();
      },
    );

    test('tapping an ayah seeks inside the same file', () async {
      final player = _FakePlayer();
      final client = _FakeClient(
        surahJson: _surahJson(1),
        timingsJson: _timingsJson,
      );
      final controller = RecitationController(
        client: client,
        player: player,
        reciter: HttpMp3QuranClient.shipped.first,
      );
      await controller.play(surah: 1, ayah: 1);
      await controller.seekToAyah(6);

      expect(player.seeks.last, const Duration(milliseconds: 34270));
      // No second fetch: the same sura file is reused.
      expect(client.calls, hasLength(1));
      controller.dispose();
    });

    test('a recitation with no timings still plays and says so', () async {
      final player = _FakePlayer();
      final controller = RecitationController(
        client: _FakeClient(surahJson: _surahJson(1)),
        player: player,
        reciter: HttpMp3QuranClient.shipped.first,
      );
      await controller.play(surah: 1, ayah: 1);

      expect(controller.state.status, RecitationStatus.playing);
      expect(controller.state.synced, isFalse);
      expect(controller.state.message, isNotNull);
      expect(player.playingNow, isTrue);
      controller.dispose();
    });

    test('no network is an error state, not a throw', () async {
      final player = _FakePlayer();
      final controller = RecitationController(
        client: _FakeClient(fail: true),
        player: player,
        reciter: HttpMp3QuranClient.shipped.first,
      );
      await controller.play(surah: 1, ayah: 1);

      expect(controller.state.status, RecitationStatus.error);
      expect(controller.state.message, contains('مفيش اتصال'));
      expect(player.playingNow, isFalse);
      controller.dispose();
    });

    test('no reciter chosen is a stated error', () async {
      final controller = RecitationController(
        client: _FakeClient(surahJson: _surahJson(1)),
        player: _FakePlayer(),
      );
      await controller.play(surah: 1);
      expect(controller.state.status, RecitationStatus.error);
      expect(controller.state.message, contains('قارئ'));
      controller.dispose();
    });

    test('switching reciter keeps asking for the same sura', () async {
      // The bug Ahmed hit showed up after changing the reciter too, so the
      // mapping is pinned per reciter, not on one of them.
      final player = _FakePlayer();
      final client = _FakeClient(
        surahJson: _surahJson(18),
        timingsJson: _timingsJson,
      );
      final controller = RecitationController(
        client: client,
        player: player,
        reciter: HttpMp3QuranClient.shipped.first,
      );
      await controller.play(surah: 18, ayah: 1);
      controller.selectReciter(HttpMp3QuranClient.shipped[1]);
      await controller.play(surah: 18, ayah: 1);

      expect(client.calls, ['mahmoud-husary/r1/18', 'muhammad-minshawi/r1/18']);
      expect(controller.state.reciter?.code, 'muhammad-minshawi');
      controller.dispose();
    });

    test('every shipped recitation is a distinct complete murattal set', () {
      final shipped = HttpMp3QuranClient.shipped;
      expect(shipped.length, 6);
      expect(shipped.map((r) => r.recitationCode).toSet(), hasLength(6));
      expect(shipped.map((r) => r.code).toSet(), hasLength(6));
      for (final reciter in shipped) {
        expect(reciter.style, 'murattal', reason: reciter.code);
        expect(reciter.complete, isTrue, reason: reciter.code);
        expect(reciter.hasAyahTimings, isTrue, reason: reciter.code);
        expect(
          reciter.recitationCode.startsWith('${reciter.code}/'),
          isTrue,
          reason: reciter.code,
        );
      }
    });

    test(
      'a different reciter drops the loaded file but keeps the ayah',
      () async {
        final player = _FakePlayer();
        final controller = RecitationController(
          client: _FakeClient(
            surahJson: _surahJson(1),
            timingsJson: _timingsJson,
          ),
          player: player,
          reciter: HttpMp3QuranClient.shipped.first,
        );
        await controller.play(surah: 1, ayah: 4);
        controller.selectReciter(HttpMp3QuranClient.shipped[1]);

        expect(controller.state.ayah, 4);
        expect(controller.state.status, RecitationStatus.idle);
        expect(player.playingNow, isFalse);
        controller.dispose();
      },
    );
  });
}
