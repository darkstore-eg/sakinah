import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_hadith/sakina_hadith.dart';

import 'fixtures/bundled_library.dart';
import 'fixtures/test_data.dart';

/// The served library, exercised through a fetcher that stands in for the
/// network. What is being tested is the order of the checks: the manifest's
/// hash before anything is read, a collection's hash before a single record is
/// shown, and a file that fails its hash never reaching the reader.
void main() {
  const manifestUrl = 'https://example.test/hadith/manifest.json';
  const base = 'https://example.test/hadith';

  String collectionPayload() => jsonEncode({
    'schema_version': 1,
    'dataset_id': 'sakinah-hadith-test:bukhari',
    'dataset_version': '1.0.0',
    'generated_at': '2026-12-30T00:00:00.000Z',
    'licences': [testLicence(sourceName: 'sunnah.com')],
    'collection': {
      'id': 'bukhari',
      'name_ar': 'صحيح البخاري',
      'name_source': 'Sahih al Bukhari',
    },
    'books': [
      {
        'id': 'bukhari-1',
        'section': 1,
        'name': 'كتاب تجريبي',
        'first': 1,
        'last': 3,
        'records': bundledRecords(),
      },
    ],
  });

  String manifestFor(String collection, {String? sha}) => jsonEncode({
    'schema_version': 1,
    'dataset_id': 'sakinah-hadith-test',
    'dataset_version': '1.0.0',
    'generated_at': '2026-12-30T00:00:00.000Z',
    'licences': [testLicence(sourceName: 'sunnah.com')],
    'collections': [
      {
        'id': 'bukhari',
        'name_ar': 'صحيح البخاري',
        'name_source': 'Sahih al Bukhari',
        'hadiths': 3,
        'graded': 2,
        'bytes': collection.length,
        'file': 'bukhari.json',
        'sha256': sha ?? sha256.convert(utf8.encode(collection)).toString(),
        'books': [
          {
            'id': 'bukhari-1',
            'section': 1,
            'name': 'كتاب تجريبي',
            'first': 1,
            'last': 3,
            'hadiths': 3,
            'graded': 2,
            'bytes': collection.length,
          },
        ],
      },
    ],
  });

  test('a manifest that does not match its pinned hash is refused', () async {
    final collection = collectionPayload();
    final lib = RemoteHadithLibrary(
      fetch: (url) async => utf8.encode(manifestFor(collection)),
      storeFor: (_) => MemoryDatasetStore(),
      manifestUrl: Uri.parse(manifestUrl),
      manifestSha256: 'deadbeef',
      releaseBase: base,
    );
    await expectLater(
      lib.loadIndex(),
      throwsA(
        isA<HadithDatasetException>().having(
          (error) => error.problems.first.code,
          'code',
          'manifest_hash_mismatch',
        ),
      ),
    );
  });

  test('with no network the index says the library is absent', () async {
    final lib = RemoteHadithLibrary(
      fetch: (url) async => throw Exception('offline'),
      storeFor: (_) => MemoryDatasetStore(),
      manifestUrl: Uri.parse(manifestUrl),
      manifestSha256: 'deadbeef',
      releaseBase: base,
    );
    await expectLater(lib.loadIndex(), throwsA(isA<HadithLibraryAbsent>()));
  });

  test(
    'a verified collection opens, and the second open reads the store',
    () async {
      final collection = collectionPayload();
      final fetches = <Uri>[];
      final store = MemoryDatasetStore();
      final lib = RemoteHadithLibrary(
        fetch: (url) async {
          fetches.add(url);
          final body = url.toString() == manifestUrl
              ? manifestFor(collection)
              : collection;
          return utf8.encode(body);
        },
        storeFor: (_) => store,
        manifestUrl: Uri.parse(manifestUrl),
        manifestSha256: sha256
            .convert(utf8.encode(manifestFor(collection)))
            .toString(),
        releaseBase: base,
      );

      final index = await lib.loadIndex();
      expect(index.collections.single.file, 'bukhari.json');

      final dataset = await lib.openBook('bukhari-1');
      expect(dataset.hadiths, hasLength(3));
      expect(
        store.current,
        isNotNull,
        reason: 'the file is kept for offline use',
      );
      expect(
        fetches.where((url) => url.toString().endsWith('bukhari.json')),
        hasLength(1),
      );

      // Same book again: no second download.
      await lib.openBook('bukhari-1');
      expect(
        fetches.where((url) => url.toString().endsWith('bukhari.json')),
        hasLength(1),
      );
    },
  );

  test(
    'a collection that fails its hash is deleted, retried once, refused',
    () async {
      final good = collectionPayload();
      final bad = good.replaceFirst(
        'نَصٌّ تَجْرِيبِيٌّ أَوَّل',
        'نَصٌّ مُبَدَّل',
      );
      var collectionFetches = 0;
      final store = MemoryDatasetStore();
      final lib = RemoteHadithLibrary(
        fetch: (url) async {
          if (url.toString() == manifestUrl) {
            return utf8.encode(manifestFor(good));
          }
          collectionFetches++;
          return utf8.encode(bad);
        },
        storeFor: (_) => store,
        manifestUrl: Uri.parse(manifestUrl),
        manifestSha256: sha256
            .convert(utf8.encode(manifestFor(good)))
            .toString(),
        releaseBase: base,
      );

      await lib.loadIndex();
      await expectLater(
        lib.openBook('bukhari-1'),
        throwsA(
          isA<HadithDatasetException>().having(
            (error) => error.problems.first.code,
            'code',
            'collection_hash_mismatch',
          ),
        ),
      );
      expect(collectionFetches, 2, reason: 'the first attempt plus one retry');
      expect(store.current, isNull, reason: 'a file that failed is never kept');
      expect(lib.openDataset, isNull, reason: 'nothing is shown');
    },
  );
}
