import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sakina_hadith/sakina_hadith.dart';

import 'test_data.dart';

/// A bundled library built from the test fixtures: one collection, one book,
/// three records. Served through the same asset loader the app uses, so the
/// section is tested through its real path.
const String testAssetRoot = 'packages/sakina_hadith/assets/hadith';

/// Records with ids shaped like the real ones, so the manifest can find the
/// book a saved hadith belongs to.
List<Map<String, Object?>> bundledRecords({
  bool includeUnverifiedLink = true,
}) => [
  testRecord(
    id: 'sunnah.com:bukhari:1',
    text: 'نَصٌّ تَجْرِيبِيٌّ أَوَّل، مَشْ حَدِيث.',
    narrator: 'راوٍ تجريبي',
    book: 'صحيح البخاري',
    source: 'sunnah.com',
    chapter: 'باب تجريبي',
    number: '1',
    grade: 'حكم تجريبي',
    scholar: 'عالِم تجريبي',
    url: 'https://sunnah.com/bukhari:1',
    takhrij: 'تخريج تجريبي',
  ),
  testRecord(
    id: 'sunnah.com:bukhari:2',
    text: 'نَصٌّ تَجْرِيبِيٌّ ثَانٍ، مَشْ حَدِيث.',
    narrator: null,
    book: 'صحيح البخاري',
    source: 'sunnah.com',
    chapter: 'باب تجريبي',
    number: '2',
    grade: null,
    scholar: null,
    status: 'NOT_VERIFIED',
    verifiedAt: null,
    url: includeUnverifiedLink
        ? 'https://sunnah.com/bukhari'
        : 'https://sunnah.com/bukhari:2',
  ),
  testRecord(
    id: 'sunnah.com:bukhari:3',
    text: 'نَصٌّ تَجْرِيبِيٌّ ثَالِث، مَشْ حَدِيث.',
    narrator: 'راوٍ تجريبي ثانٍ',
    book: 'صحيح البخاري',
    source: 'sunnah.com',
    chapter: 'باب تجريبي ثانٍ',
    number: '3',
    grade: 'حكم تجريبي',
    scholar: 'عالِم تجريبي',
    status: 'NEEDS_REVIEW',
    verifiedAt: null,
    url: 'https://sunnah.com/bukhari',
  ),
];

String bookPayload({bool includeUnverifiedLink = true}) => jsonEncode({
  'schema_version': 1,
  'dataset_id': 'test:bukhari:1',
  'dataset_version': '1.0.0',
  'generated_at': '2026-12-30T00:00:00.000Z',
  'licences': [testLicence(sourceName: 'sunnah.com')],
  'records': bundledRecords(includeUnverifiedLink: includeUnverifiedLink),
  'curated_ids': <String>[],
});

String manifestPayload({String bookId = 'bukhari-1'}) {
  final payload = bookPayload();
  return jsonEncode({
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
        'bytes': payload.length,
        'books': [
          {
            'id': bookId,
            'section': 1,
            'name': 'كتاب تجريبي',
            'first': 1,
            'last': 3,
            'hadiths': 3,
            'graded': 2,
            'bytes': payload.length,
            'sha256': sha256.convert(utf8.encode(payload)).toString(),
          },
        ],
      },
    ],
  });
}

/// The loader the section sees: manifest plus one book asset.
Future<String?> Function(String) testAssetLoader({
  String bookId = 'bukhari-1',
  bool includeUnverifiedLink = true,
}) => (path) async {
  if (path == '$testAssetRoot/manifest.json') {
    return manifestPayload(bookId: bookId);
  }
  if (path == '$testAssetRoot/books/$bookId.json') {
    return bookPayload(includeUnverifiedLink: includeUnverifiedLink);
  }
  return null;
};

BundledHadithLibrary testLibrary({
  String bookId = 'bukhari-1',
  bool includeUnverifiedLink = true,
}) => BundledHadithLibrary(
  load: testAssetLoader(
    bookId: bookId,
    includeUnverifiedLink: includeUnverifiedLink,
  ),
);
