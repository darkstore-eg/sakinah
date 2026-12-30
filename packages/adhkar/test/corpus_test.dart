import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_adhkar/sakina_adhkar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('shipped corpus', () {
    late AdhkarCorpus corpus;

    setUpAll(() async {
      final raw = await rootBundle.loadString(
        'assets/adhkar_hisn_almuslim.json',
      );
      corpus = AdhkarCorpus.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
    });

    test('carries the book and its pinned dataset identity', () {
      expect(corpus.source.bookAr, contains('حصن المسلم'));
      expect(corpus.source.authorAr, contains('القحطاني'));
      expect(corpus.source.dataset, 'asellam/HisnElMuslim');
      expect(corpus.source.datasetCommit, hasLength(40));
      expect(corpus.source.datasetSha256, hasLength(64));
      expect(corpus.source.datasetLicense, contains('MIT'));
    });

    test('has every chapter and dhikr of the source file', () {
      expect(corpus.categories, hasLength(133));
      expect(corpus.totalDhikr, 302);
      for (final category in corpus.categories) {
        expect(category.title.trim(), isNotEmpty);
        expect(category.items, isNotEmpty);
      }
    });

    test('every dhikr has text, a reference and a repeat count', () {
      for (final category in corpus.categories) {
        for (final dhikr in category.items) {
          expect(dhikr.text.trim(), isNotEmpty, reason: dhikr.id);
          expect(dhikr.reference.trim(), isNotEmpty, reason: dhikr.id);
          expect(dhikr.count, greaterThanOrEqualTo(1), reason: dhikr.id);
        }
      }
    });

    test('ids are unique and resolvable', () {
      for (final category in corpus.categories) {
        for (final dhikr in category.items) {
          expect(corpus.dhikrById(dhikr.id), same(dhikr));
          expect(corpus.categoryOf(dhikr), same(category));
        }
      }
    });

    test('repeats the book asks for are present', () {
      final counts = <int>{};
      for (final category in corpus.categories) {
        for (final dhikr in category.items) {
          counts.add(dhikr.count);
        }
      }
      // The book uses 1, 3, 4, 7, 10, 33, 34 and 100 repetitions.
      expect(counts, containsAll(<int>[1, 3, 33, 34, 100]));
    });
  });

  group('parsing', () {
    Map<String, Object?> validJson() => <String, Object?>{
          'meta': <String, Object?>{
            'book_ar': 'كتاب',
            'author_ar': 'مؤلف',
            'dataset': 'repo',
            'dataset_url': 'https://example.invalid/x',
            'dataset_commit': 'a' * 40,
            'dataset_sha256': 'b' * 64,
            'dataset_license': 'MIT',
          },
          'categories': <Object?>[
            <String, Object?>{
              'id': '01',
              'title': 'باب',
              'items': <Object?>[
                <String, Object?>{
                  'id': '01-01',
                  'text': 'ذكر',
                  'count': 3,
                  'reference': 'البخاري',
                },
              ],
            },
          ],
        };

    test('accepts a well-formed corpus', () {
      final corpus = AdhkarCorpus.fromJson(validJson());
      expect(corpus.totalDhikr, 1);
      expect(corpus.categories.single.items.single.count, 3);
    });

    test('refuses a dhikr without text instead of showing a blank card', () {
      final json = validJson();
      final categories = json['categories']! as List<Object?>;
      final items = (categories.first as Map)['items']! as List<Object?>;
      (items.first as Map)['text'] = '   ';
      expect(() => AdhkarCorpus.fromJson(json), throwsFormatException);
    });

    test('refuses a dhikr without a reference', () {
      final json = validJson();
      final categories = json['categories']! as List<Object?>;
      final items = (categories.first as Map)['items']! as List<Object?>;
      (items.first as Map)['reference'] = '';
      expect(() => AdhkarCorpus.fromJson(json), throwsFormatException);
    });

    test('refuses a repeat count of zero or a non-number', () {
      final json = validJson();
      final categories = json['categories']! as List<Object?>;
      final items = (categories.first as Map)['items']! as List<Object?>;
      (items.first as Map)['count'] = 0;
      expect(() => AdhkarCorpus.fromJson(json), throwsFormatException);
      (items.first as Map)['count'] = '3';
      expect(() => AdhkarCorpus.fromJson(json), throwsFormatException);
    });

    test('refuses duplicate ids', () {
      final json = validJson();
      final categories = json['categories']! as List<Object?>;
      final items = (categories.first as Map)['items']! as List<Object?>;
      items.add(Map<String, Object?>.from(items.first as Map));
      expect(() => AdhkarCorpus.fromJson(json), throwsFormatException);
    });
  });
}
