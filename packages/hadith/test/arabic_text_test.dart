import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_hadith/sakina_hadith.dart';

void main() {
  group('normalizeArabic', () {
    test('drops diacritics and tatweel', () {
      expect(normalizeArabic('صَحِيحٌ'), 'صحيح');
      expect(normalizeArabic('مُحَمَّـــد'), 'محمد');
    });

    test('folds alef, ya and ta marbuta forms', () {
      expect(normalizeArabic('أَحْمَد'), normalizeArabic('احمد'));
      expect(normalizeArabic('إسلام'), normalizeArabic('اسلام'));
      expect(normalizeArabic('آية'), normalizeArabic('ايه'));
      expect(normalizeArabic('مُصْطَفَى'), normalizeArabic('مصطفي'));
      expect(normalizeArabic('سُنَّة'), normalizeArabic('سنه'));
    });

    test('folds hamza carriers', () {
      expect(normalizeArabic('مُؤْمِن'), normalizeArabic('مومن'));
      expect(normalizeArabic('شَيْئًا'), normalizeArabic('شييا'));
    });

    test('turns Arabic-Indic digits into Latin ones', () {
      expect(normalizeArabic('٤٢'), '42');
      expect(normalizeArabic('۴۲'), '42');
    });

    test('collapses whitespace and trims', () {
      expect(normalizeArabic('  أ   ب  '), 'ا ب');
    });
  });

  group('searchTokens', () {
    test('drops duplicates and empty tokens', () {
      expect(searchTokens('صحيح  صحيح   بخاري'), ['صحيح', 'بخاري']);
      expect(searchTokens('   '), isEmpty);
    });
  });
}
