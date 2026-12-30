import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_hadith/sakina_hadith.dart';

import 'fixtures/test_data.dart';

void main() {
  group('bundle', () {
    test('reads a valid dataset and round-trips it', () {
      final bundle = HadithBundle.fromJson(testDataset());
      expect(bundle.datasetId, 'sakina-hadith-test');
      expect(bundle.version, const DatasetVersion(1, 0, 0));
      expect(bundle.records, hasLength(7));
      expect(bundle.licences, hasLength(2));
      final again = HadithBundle.fromJsonString(bundle.toJsonString());
      expect(again.toJson(), bundle.toJson());
    });

    test('an unsupported schema version rejects the whole file', () {
      final bundle = HadithBundle.fromJson(testDataset(schemaVersion: 99));
      final problems = bundle.validate();
      expect(problems.map((p) => p.code), contains('schema_unsupported'));
      expect(problems.any((p) => p.isDatasetScoped), isTrue);
      expect(
        () => HadithDataset.fromBundle(bundle),
        throwsA(isA<HadithDatasetException>()),
      );
    });

    test('duplicate record ids reject the whole file', () {
      final bundle = HadithBundle.fromJson(
        testDataset(
          records: [
            testRecord(id: 'test:1'),
            testRecord(id: 'test:1', url: 'https://example.test/hadith/1b'),
          ],
        ),
      );
      expect(
        bundle.validate().map((p) => p.code),
        contains('record_id_duplicate'),
      );
    });

    test('a source with no licence is refused', () {
      final bundle = HadithBundle.fromJson(
        testDataset(
          records: [
            testRecord(id: 'test:1'),
            testRecord(
              id: 'test:2',
              source: 'مصدر بدون ترخيص',
              url: 'https://example.test/hadith/2',
            ),
          ],
        ),
      );
      final problem = bundle.validate().firstWhere(
        (p) => p.code == 'record_source_unlicensed',
      );
      expect(problem.recordId, 'test:2');
      // Withheld, not shown: the licensed record still loads.
      final dataset = HadithDataset.fromBundle(bundle);
      expect(dataset.hadiths.map((h) => h.id), ['test:1']);
      expect(dataset.withheld.single.recordId, 'test:2');
    });

    test('a curated id that is not in the dataset is reported', () {
      final bundle = HadithBundle.fromJson(
        testDataset(curatedIds: ['test:1', 'test:404']),
      );
      expect(
        bundle.validate().map((p) => p.code),
        contains('curated_id_unknown'),
      );
    });

    test('a licence with no basis or no grantor is refused', () {
      final json = testDataset();
      json['licences'] = [
        {
          'source_name': testSourceName,
          'basis': '',
          'granted_by': '',
          'granted_on': '2026-12-30T00:00:00.000Z',
          'expires_on': null,
          'attribution': '',
        },
      ];
      final bundle = HadithBundle.fromJson(json);
      final codes = bundle.validate().map((p) => p.code).toSet();
      expect(
        codes,
        containsAll(['licence_basis_missing', 'licence_grantor_missing']),
      );
    });

    test('a licence can carry an end date, and reports expiry', () {
      final licence = DatasetLicence.fromJson(
        testLicence(expiresOn: '2026-06-01T00:00:00.000Z'),
        'اختبار',
      );
      expect(licence.hasExpiredAt(DateTime.utc(2026, 5, 31)), isFalse);
      expect(licence.hasExpiredAt(DateTime.utc(2026, 6, 1)), isTrue);
      // No end date recorded means no expiry claim.
      final open = DatasetLicence.fromJson(testLicence(), 'اختبار');
      expect(open.expiresOn, isNull);
      expect(open.hasExpiredAt(DateTime.utc(2099)), isFalse);
    });

    test('a bundle that is not JSON is refused, not silently empty', () {
      expect(
        () => HadithBundle.fromJsonString('{not json'),
        throwsFormatException,
      );
      expect(
        () => HadithBundle.fromJsonString(
          jsonEncode(<String, Object?>{'records': <Object?>[]}),
        ),
        throwsFormatException,
      );
    });
  });
}
