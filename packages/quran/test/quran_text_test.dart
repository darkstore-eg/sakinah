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
