import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_quran/quran.dart';

QuranText _load() =>
    QuranText.parse(File('assets/data/quran.json').readAsStringSync());

void main() {
  group('the shipped KFGQPC text', () {
    late QuranText text;
    setUpAll(() => text = _load());

    test('has 114 suras, 6236 ayat and 604 pages', () {
      expect(text.suras.length, 114);
      expect(text.ayat.length, 6236);
      expect(text.source.pageCount, 604);
      expect(text.source.publisher, contains('مجمع الملك فهد'));
    });

    test('sura boundaries match the mushaf', () {
      expect(text.surah(1)!.nameAr, 'الفاتحة');
      expect(text.surah(1)!.ayahCount, 7);
      expect(text.surah(2)!.ayahCount, 286);
      expect(text.surah(2)!.firstPage, 2);
      expect(text.surah(18)!.firstPage, 293);
      expect(text.surah(114)!.ayahCount, 6);
      expect(text.surah(114)!.firstPage, 604);
      expect(text.surah(115), isNull);
      expect(
        text.suras.fold<int>(0, (sum, sura) => sum + sura.ayahCount),
        6236,
      );
    });

    test('every ayah sits on a page and inside the 15-line grid', () {
      for (final ayah in text.ayat) {
        expect(ayah.page, inInclusiveRange(1, 604));
        expect(ayah.firstLine, inInclusiveRange(1, linesPerPage));
        expect(ayah.lastLine, greaterThanOrEqualTo(ayah.firstLine));
        expect(ayah.lastLine, inInclusiveRange(1, linesPerPage));
        expect(ayah.text, isNotEmpty);
      }
    });

    test('page 1 holds the seven ayat of al-Fatiha', () {
      final ayat = text.ayatOnPage(1);
      expect(ayat.length, 7);
      expect(ayat.first.reference, '1:1');
      expect(ayat.last.reference, '1:7');
    });

    test('an ayah can be found by the line it sits on', () {
      // Page 3 opens with the tail of 2:6 and runs on through al-Baqara.
      final first = text.ayatAtLine(3, 1);
      expect(first, isNotEmpty);
      expect(first.first.sura, 2);
      // Every ayah on the page is reachable from the line it starts on.
      for (final ayah in text.ayatOnPage(3)) {
        expect(
          text.ayatAtLine(3, ayah.firstLine).map((a) => a.reference),
          contains(ayah.reference),
        );
      }
      // Every line of a page maps to at least one ayah.
      for (var line = 1; line <= linesPerPage; line++) {
        expect(text.ayatAtLine(3, line), isNotEmpty, reason: 'line $line');
      }
    });

    test('every page ships 15 measured line positions', () {
      expect(text.lineCenters.length, 604);
      for (final page in text.lineCenters) {
        expect(page.length, linesPerPage);
        for (var i = 1; i < page.length; i++) {
          expect(page[i], greaterThan(page[i - 1]));
        }
      }
    });

    test('a tap maps to the printed line, not to height/15', () {
      // On page 3 the first printed line is centred at y=228 px of 2083,
      // while height/15 would put it at 69 px.
      expect(text.lineAt(3, 228), 1);
      expect(text.lineAt(3, 343), 2);
      expect(text.lineAt(3, 228 + 115 * 4), 5);
      // A tap in the blank margin above the first line still selects line 1.
      expect(text.lineAt(3, 0), 1);
      // And below the last line selects the last one.
      expect(text.lineAt(3, 2082), 15);
    });

    test('the opening pages use their own measured grid', () {
      // Al-Fatiha is centred on the page: its first line sits at y=487.
      expect(text.lineAt(1, 487), 1);
      expect(text.lineAt(1, 755), 2);
      // The tap that lands on ayah 1 of al-Fatiha (line 2) selects it.
      expect(text.ayatAtLine(1, text.lineAt(1, 755)).first.reference, '1:1');
    });

    test('the sura to play is the one that starts on the page', () {
      // Page 293 opens with al-Isra 105 and al-Kahf begins on it. Playing
      // "the sura of the first ayah" there played al-Isra instead of al-Kahf.
      expect(text.surahStartingOnPage(293)?.number, 18);
      expect(text.surahAtPage(293), 18);
      expect(text.ayatOnPage(293).first.sura, 17);

      // A page that starts inside a sura plays that sura.
      expect(text.surahStartingOnPage(294), isNull);
      expect(text.surahAtPage(294), 18);

      // The known openings, by number.
      expect(text.surahAtPage(text.surah(1)!.firstPage), 1);
      expect(text.surahAtPage(text.surah(18)!.firstPage), 18);
      expect(text.surahAtPage(text.surah(93)!.firstPage), 93);
      // Page 604 starts an-Nas, al-Falaq and al-Ikhlas; the page answers
      // with the first, and the reader carries the sura the user picked.
      expect(text.surahAtPage(text.surah(114)!.firstPage), 112);
    });

    test('a page that starts several suras answers with the first of them', () {
      // Page 604 holds an-Nas, al-Falaq and al-Ikhlas, so the page alone
      // cannot name one: the reader carries the sura the user picked.
      expect(text.surahAtPage(604), 112);
      expect(text.suras.where((s) => s.firstPage == 604).length, 3);
    });

    test('pages never lose ayat', () {
      final seen = <String>{};
      for (var page = 1; page <= 604; page++) {
        for (final ayah in text.ayatOnPage(page)) {
          seen.add(ayah.reference);
        }
      }
      expect(seen.length, 6236);
    });
  });

  group('normalisation', () {
    test('drops diacritics and the ayah ornament', () {
      expect(normalizeArabic('بِسۡمِ ٱللَّهِ'), 'بسم الله');
      expect(normalizeArabic('ٱلۡحَمۡدُ لِلَّهِ ۝٢'), 'الحمد لله');
    });

    test('folds alef, ya and ta-marbuta spellings together', () {
      expect(normalizeArabic('إبراهيم'), normalizeArabic('ابراهيم'));
      expect(normalizeArabic('موسى'), normalizeArabic('موسي'));
      expect(normalizeArabic('رحمة'), normalizeArabic('رحمه'));
    });
  });

  group('search', () {
    late QuranText text;
    setUpAll(() => text = _load());

    test('finds an ayah typed without diacritics', () {
      final hits = text.search('بسم الله الرحمن الرحيم');
      expect(hits, isNotEmpty);
      expect(hits.first.ayah.reference, '1:1');
    });

    test('searches the whole mushaf, not one page', () {
      final hits = text.search('الكوثر');
      expect(hits, isNotEmpty);
      expect(hits.first.ayah.page, greaterThan(600));
    });

    test('an empty query matches nothing', () {
      expect(text.search('   '), isEmpty);
      expect(text.search(''), isEmpty);
    });

    test('respects the result limit', () {
      final hits = text.search('الله', limit: 5);
      expect(hits.length, 5);
    });
  });
}
