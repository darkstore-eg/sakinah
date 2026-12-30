import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_hadith/sakina_hadith.dart';

import 'fixtures/test_data.dart';

void main() {
  group('loading', () {
    test('withholds records that break a rule, and keeps the rest', () {
      final dataset = testHadithDataset();
      expect(dataset.hadiths.map((h) => h.id), [
        'test:1',
        'test:2',
        'test:3',
        'test:4',
        'test:5',
      ]);
      expect(dataset.withheld.map((w) => w.recordId), ['test:6', 'test:7']);
      expect(
        dataset.withheld
            .firstWhere((w) => w.recordId == 'test:6')
            .problems
            .map((p) => p.code),
        contains('grade_without_scholar'),
      );
      expect(
        dataset.withheld
            .firstWhere((w) => w.recordId == 'test:7')
            .problems
            .map((p) => p.code),
        contains('content_sha256_mismatch'),
      );
    });

    test('a withheld record is not reachable at all', () {
      final dataset = testHadithDataset();
      expect(dataset.byId('test:6'), isNull);
      expect(dataset.search('سادس'), isEmpty);
    });
  });

  group('browse', () {
    test('books keep the source order, not alphabetical', () {
      final dataset = testHadithDataset();
      expect(dataset.books.map((b) => b.bookName), [
        'كتاب تجريبي',
        'كتاب تجريبي ثانٍ',
      ]);
      expect(dataset.books.map((b) => b.sourceName), [
        testSourceName,
        testSourceName2,
      ]);
    });

    test('chapters keep the order the dataset lists them', () {
      final book = testHadithDataset().books.first;
      expect(book.chapters.map((c) => c.chapterName), ['باب تجريبي', null]);
      expect(book.chapters.first.hadiths.map((h) => h.id), ['test:1']);
      expect(book.chapters.last.hadiths.map((h) => h.id), [
        'test:2',
        'test:4',
        'test:5',
      ]);
    });

    test('counts and lookups agree', () {
      final dataset = testHadithDataset();
      expect(dataset.books.first.count, 4);
      expect(dataset.books.last.count, 1);
      expect(
        dataset.bookByKey(dataset.books.last.key)?.bookName,
        'كتاب تجريبي ثانٍ',
      );
      expect(dataset.bookByKey('nope'), isNull);
    });
  });

  group('search', () {
    test('ignores diacritics and hamza forms', () {
      final dataset = testHadithDataset();
      expect(dataset.search('نص تجريبي ثالث').map((h) => h.id), ['test:3']);
      expect(dataset.search('نَصّ تَجْرِيبِيّ ثَالِث').map((h) => h.id), [
        'test:3',
      ]);
    });

    test('searches narrator, book and number too', () {
      final dataset = testHadithDataset();
      expect(dataset.search('راوٍ تجريبي ثانٍ').map((h) => h.id), ['test:3']);
      expect(dataset.search('كتاب تجريبي ثانٍ').map((h) => h.id), ['test:3']);
      expect(dataset.search('11').map((h) => h.id), ['test:5']);
    });

    test('an empty or unmatched query returns nothing', () {
      final dataset = testHadithDataset();
      expect(dataset.search('   '), isEmpty);
      expect(dataset.search('كلمة مش موجودة'), isEmpty);
    });

    test('results keep dataset order', () {
      final dataset = testHadithDataset();
      expect(dataset.search('تجريبي').map((h) => h.id), [
        'test:1',
        'test:2',
        'test:3',
        'test:4',
        'test:5',
      ]);
    });
  });

  group('curated', () {
    test('follows the dataset order and skips withheld ids', () {
      final dataset = testHadithDataset();
      expect(dataset.curated().map((h) => h.id), ['test:3', 'test:1']);
      final withWithheld = HadithDataset.fromBundle(
        HadithBundle.fromJson(testDataset(curatedIds: ['test:1', 'test:6'])),
      );
      expect(withWithheld.curated().map((h) => h.id), ['test:1']);
      expect(withWithheld.curatedIds, ['test:1']);
    });
  });
}
