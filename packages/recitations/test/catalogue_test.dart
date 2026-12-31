import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_recitations/sakina_recitations.dart';

/// The shapes below are copies of what api.mp3quran.net/v4 answered on
/// 2026-12-31 for `abdulbasit-abdulsamad/r3`, trimmed to the fields this
/// section reads.
const Map<String, dynamic> _recitation = <String, dynamic>{
  'data': <String, dynamic>{
    'code': 'abdulbasit-abdulsamad/r3',
    'style': 'murattal',
    'audio': <String, dynamic>{
      'base': 'https://server7.mp3quran.net/basit/',
      'files': <String, dynamic>{'original': '{surah:03d}.mp3'},
    },
  },
  'meta': <String, dynamic>{'catalogue_version': 117, 'locale': 'ar'},
};

const Map<String, dynamic> _surahs = <String, dynamic>{
  'data': <dynamic>[
    <String, dynamic>{
      'surah': 1,
      'duration_ms': 47000,
      'files': <String, dynamic>{
        'original': <String, dynamic>{'bytes': null, 'sha256': null},
      },
    },
    <String, dynamic>{
      'surah': 2,
      'duration_ms': 9691000,
      'files': <String, dynamic>{
        'original': <String, dynamic>{'bytes': null, 'sha256': null},
      },
    },
  ],
};

void main() {
  test('a recitation and its durations become 114 playable suras', () {
    final suras = parseSurahs(recitation: _recitation, surahs: _surahs);
    expect(suras, hasLength(114));
    expect(suras.first.surah, 1);
    expect(suras.last.surah, 114);
    expect(
      suras.first.url,
      'https://server7.mp3quran.net/basit/001.mp3',
      reason: 'the URL is the catalogue base plus its own name pattern',
    );
    expect(suras[1].url, 'https://server7.mp3quran.net/basit/002.mp3');
    expect(suras.last.url, 'https://server7.mp3quran.net/basit/114.mp3');
    expect(suras.first.duration, const Duration(seconds: 47));
    expect(suras[1].duration, const Duration(seconds: 9691));
    // A sura the durations response did not mention still has a URL.
    expect(suras[9].duration, Duration.zero);
    expect(suras[9].url, endsWith('/010.mp3'));
  });

  test('without durations the suras still play', () {
    final suras = parseSurahs(recitation: _recitation, surahs: null);
    expect(suras, hasLength(114));
    expect(suras.every((sura) => sura.duration == Duration.zero), isTrue);
    expect(suras.every((sura) => sura.url.endsWith('.mp3')), isTrue);
  });

  test('a recitation with no audio block is an error the reader can show', () {
    expect(
      () => parseSurahs(
        recitation: const <String, dynamic>{
          'data': <String, dynamic>{'code': 'x/r1'},
        },
      ),
      throwsA(isA<RecitationUnavailable>()),
    );
    expect(
      () =>
          parseSurahs(recitation: const <String, dynamic>{'data': 'not a map'}),
      throwsA(isA<RecitationUnavailable>()),
    );
  });

  test('the name pattern is filled, not guessed', () {
    expect(
      surahUrl('https://a.example/x/', '{surah:03d}.mp3', 7),
      'https://a.example/x/007.mp3',
    );
    expect(
      surahUrl('https://a.example/x', '{surah:03d}.mp3', 114),
      'https://a.example/x/114.mp3',
    );
    expect(
      surahUrl('https://a.example/x/', '{surah:02d}.mp3', 7),
      'https://a.example/x/07.mp3',
    );
    expect(
      surahUrl('https://a.example/x/', 'surah-{surah}.mp3', 7),
      'https://a.example/x/surah-7.mp3',
    );
  });
}
