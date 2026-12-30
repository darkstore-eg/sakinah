import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_hadith/sakina_hadith.dart';

import 'fixtures/test_data.dart';

void main() {
  group('a complete record', () {
    test('has no problems and reads back every field', () {
      final hadith = testHadith();
      expect(hadith.validate(), isEmpty);
      expect(hadith.isVerified, isTrue);
      expect(hadith.rulings.single.grade, 'حكم تجريبي');
      expect(hadith.rulings.single.scholarName, 'عالِم تجريبي');
      expect(hadith.sourceUrl, 'https://example.test/hadith/1');
    });

    test('round-trips through JSON without losing a field', () {
      final hadith = testHadith(
        takhrij: 'تخريج تجريبي',
        rulings: const [
          HadithRuling(
            grade: 'حكم تجريبي ثانٍ',
            scholarName: 'عالِم تجريبي ثانٍ',
          ),
        ],
      );
      final copy = Hadith.fromJson(hadith.toJson(), 'اختبار');
      expect(copy.toJson(), hadith.toJson());
      expect(copy.additionalRulings.single.scholarName, 'عالِم تجريبي ثانٍ');
    });
  });

  group('optional fields', () {
    test('stay null when the source does not provide them', () {
      final hadith = testHadith(
        narrator: null,
        grade: null,
        scholar: null,
        chapter: null,
        number: null,
        takhrij: null,
      );
      expect(hadith.validate(), isEmpty);
      expect(hadith.narrator, isNull);
      expect(hadith.hadithGrade, isNull);
      expect(hadith.chapterName, isNull);
      expect(hadith.rulings, isEmpty);
      // Nothing was substituted for the missing values.
      expect(hadith.toJson()['narrator'], isNull);
      expect(hadith.toJson()['hadith_grade'], isNull);
    });
  });

  group('a grade never travels without its scholar', () {
    test('a grade with no scholar is a problem', () {
      final hadith = testHadith(scholar: null);
      final codes = hadith.validate().map((p) => p.code).toList();
      expect(codes, contains('grade_without_scholar'));
    });

    test('a scholar with no grade is a problem', () {
      final hadith = testHadith(grade: null);
      final codes = hadith.validate().map((p) => p.code).toList();
      expect(codes, contains('scholar_without_grade'));
    });

    test('two scholars rulings stay separate and attributed', () {
      final hadith = testHadith(
        rulings: const [
          HadithRuling(
            grade: 'حكم تجريبي ثانٍ',
            scholarName: 'عالِم تجريبي ثانٍ',
          ),
        ],
      );
      expect(hadith.validate(), isEmpty);
      expect(hadith.rulings, hasLength(2));
      expect(hadith.rulings.map((r) => r.scholarName).toSet(), {
        'عالِم تجريبي',
        'عالِم تجريبي ثانٍ',
      });
    });

    test('the same ruling twice is a problem', () {
      final hadith = testHadith(
        rulings: const [
          HadithRuling(grade: 'حكم تجريبي', scholarName: 'عالِم تجريبي'),
        ],
      );
      final codes = hadith.validate().map((p) => p.code).toList();
      expect(codes, contains('ruling_duplicate'));
    });

    test('an additional ruling missing its scholar is a problem', () {
      final hadith = testHadith(
        rulings: const [
          HadithRuling(grade: 'حكم تجريبي ثانٍ', scholarName: ' '),
        ],
      );
      final codes = hadith.validate().map((p) => p.code).toList();
      expect(codes, contains('ruling_incomplete'));
    });
  });

  group('truncation', () {
    test('shortened text without a note is a problem', () {
      final hadith = testHadith(textIsComplete: false);
      final codes = hadith.validate().map((p) => p.code).toList();
      expect(codes, contains('truncation_note_missing'));
      expect(hadith.isTruncated, isTrue);
    });

    test('shortened text with a note is allowed and flagged', () {
      final hadith = testHadith(
        textIsComplete: false,
        truncationNote: 'اختصار تجريبي معلن.',
      );
      expect(hadith.validate(), isEmpty);
      expect(hadith.isTruncated, isTrue);
    });

    test('a note on complete text is contradictory', () {
      final hadith = testHadith(truncationNote: 'اختصار مش موجود.');
      final codes = hadith.validate().map((p) => p.code).toList();
      expect(codes, contains('truncation_note_without_truncation'));
    });
  });

  group('verification states', () {
    test('verified without a date is not verified', () {
      final hadith = testHadith(verifiedAt: null);
      expect(hadith.isVerified, isFalse);
      final codes = hadith.validate().map((p) => p.code).toList();
      expect(codes, contains('verified_without_date'));
    });

    test('every other state is never reported as verified', () {
      for (final status in [
        'NEEDS_REVIEW',
        'SOURCE_UNAVAILABLE',
        'NOT_VERIFIED',
      ]) {
        final hadith = testHadith(status: status, verifiedAt: null);
        expect(hadith.isVerified, isFalse, reason: status);
        expect(hadith.verificationStatus.wireName, status);
      }
    });

    test('the wire names are the four the specification names', () {
      expect(VerificationStatus.values.map((s) => s.wireName), [
        'VERIFIED',
        'NEEDS_REVIEW',
        'SOURCE_UNAVAILABLE',
        'NOT_VERIFIED',
      ]);
      expect(
        () => VerificationStatus.fromWire('AUTHENTIC'),
        throwsFormatException,
      );
    });
  });

  group('source link', () {
    test('is required', () {
      final hadith = testHadith(url: '');
      expect(
        hadith.validate().map((p) => p.code),
        contains('source_url_missing'),
      );
    });

    test('must be HTTPS', () {
      final hadith = testHadith(url: 'http://example.test/hadith/1');
      expect(
        hadith.validate().map((p) => p.code),
        contains('source_url_not_https'),
      );
    });
  });

  group('the text is not altered', () {
    test('a matching hash passes', () {
      expect(testHadith().validate(), isEmpty);
    });

    test('an edited text is caught by its hash', () {
      final record = testRecord();
      record['arabic_text'] = 'نَصٌّ تَجْرِيبِيٌّ مُعَدَّل.';
      final hadith = Hadith.fromJson(record, 'اختبار');
      expect(
        hadith.validate().map((p) => p.code),
        contains('content_sha256_mismatch'),
      );
    });

    test('a malformed hash is a problem, not a pass', () {
      final hadith = testHadith().toJson()..['content_sha256'] = 'xyz';
      expect(
        Hadith.fromJson(hadith, 'اختبار').validate().map((p) => p.code),
        contains('content_sha256_malformed'),
      );
    });
  });

  group('strict schema', () {
    test('an unknown field is refused', () {
      final record = testRecord()..['summary'] = 'ملخص مختصر';
      expect(() => Hadith.fromJson(record, 'اختبار'), throwsFormatException);
    });

    test('a missing required field is refused', () {
      final record = testRecord()..remove('source_url');
      expect(() => Hadith.fromJson(record, 'اختبار'), throwsFormatException);
    });

    test('an unknown verification status is refused', () {
      final record = testRecord()..['verification_status'] = 'AUTHENTIC';
      expect(() => Hadith.fromJson(record, 'اختبار'), throwsFormatException);
    });
  });
}
