import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_hadith/sakina_hadith.dart';

import 'fixtures/test_data.dart';

void main() {
  group('share text', () {
    test('carries the text verbatim, the attribution and the source link', () {
      final hadith = testHadith(takhrij: 'تخريج تجريبي');
      final text = buildShareText(hadith);
      expect(text, startsWith(hadith.arabicText));
      expect(text, contains('الراوي: راوٍ تجريبي'));
      expect(text, contains('الكتاب: كتاب تجريبي'));
      expect(text, contains('الباب: باب تجريبي'));
      expect(text, contains('رقم الحديث: 1'));
      expect(text, contains('الحكم: حكم تجريبي — عالِم تجريبي'));
      expect(text, contains('التخريج: تخريج تجريبي'));
      expect(text, contains('المصدر: مصدر تجريبي'));
      expect(text.trimRight(), endsWith('https://example.test/hadith/1'));
    });

    test('writes no line for what the record does not have', () {
      final hadith = testHadith(
        narrator: null,
        grade: null,
        scholar: null,
        chapter: null,
        number: null,
      );
      final text = buildShareText(hadith);
      expect(text, isNot(contains('الراوي')));
      expect(text, isNot(contains('الحكم')));
      expect(text, isNot(contains('الباب')));
      expect(text, isNot(contains('رقم الحديث')));
      expect(text, isNot(contains('التخريج')));
    });

    test('shows every ruling with its own scholar', () {
      final hadith = testHadith(
        rulings: const [
          HadithRuling(
            grade: 'حكم تجريبي ثانٍ',
            scholarName: 'عالِم تجريبي ثانٍ',
          ),
        ],
      );
      final text = buildShareText(hadith);
      expect(text, contains('الحكم: حكم تجريبي — عالِم تجريبي\n'));
      expect(text, contains('الحكم: حكم تجريبي ثانٍ — عالِم تجريبي ثانٍ'));
    });

    test('declares a truncation', () {
      final hadith = testHadith(
        textIsComplete: false,
        truncationNote: 'اختصار تجريبي معلن.',
      );
      expect(buildShareText(hadith), contains('اختصار تجريبي معلن.'));
    });
  });
}
