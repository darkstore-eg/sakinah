import 'dart:convert';

import 'package:sakina_hadith/sakina_hadith.dart';

/// Synthetic records for tests only.
///
/// Nothing here is a hadith. The text is neutral Arabic, and the narrator,
/// book, chapter, number, grade, scholar and source are all explicitly named
/// as test data, so a fixture can never be mistaken for narration or for a
/// real scholar's ruling. `no_shipped_content_test.dart` checks that none of
/// it reaches `lib/` or the app.
const String testSourceName = 'مصدر تجريبي';
const String testSourceName2 = 'مصدر تجريبي ثانٍ';
const String testFixtureMarker = 'تجريبي';

Map<String, Object?> testLicence({
  String sourceName = testSourceName,
  String basis = 'بيانات اختبار داخل الاختبارات فقط، مش إذن حقيقي.',
  String grantedBy = 'اختبار آلي',
  String grantedOn = '2026-12-30T00:00:00.000Z',
  String? expiresOn,
  String attribution = 'بيانات اختبار',
}) => {
  'source_name': sourceName,
  'basis': basis,
  'granted_by': grantedBy,
  'granted_on': grantedOn,
  'expires_on': expiresOn,
  'attribution': attribution,
};

Map<String, Object?> testRecord({
  String id = 'test:1',
  String text = 'نَصٌّ تَجْرِيبِيٌّ لِلْاِخْتِبَارِ فَقَط، مَشْ حَدِيث.',
  String? narrator = 'راوٍ تجريبي',
  String book = 'كتاب تجريبي',
  String? chapter = 'باب تجريبي',
  String? number = '1',
  String? grade = 'حكم تجريبي',
  String? scholar = 'عالِم تجريبي',
  String source = testSourceName,
  String? url = 'https://example.test/hadith/1',
  String? takhrij,
  String language = 'ar',
  String status = 'VERIFIED',
  String? verifiedAt = '2026-12-30T00:00:00.000Z',
  List<Map<String, Object?>>? rulings,
  bool textIsComplete = true,
  String? truncationNote,
  String? hash,
}) => {
  'id': id,
  'arabic_text': text,
  'narrator': narrator,
  'book_name': book,
  'chapter_name': chapter,
  'hadith_number': number,
  'hadith_grade': grade,
  'scholar_name': scholar,
  'source_name': source,
  'source_url': url,
  'takhrij': takhrij,
  'language': language,
  'verification_status': status,
  'last_verified_at': verifiedAt,
  'rulings': ?rulings,
  'text_is_complete': textIsComplete,
  'truncation_note': truncationNote,
  'content_sha256': hash ?? sha256OfText(text),
};

/// A dataset of five usable records plus two that must be withheld, spread
/// over two books, two sources and four verification states.
Map<String, Object?> testDataset({
  List<Map<String, Object?>>? records,
  List<String>? curatedIds,
  int schemaVersion = 1,
  String datasetVersion = '1.0.0',
}) => {
  'schema_version': schemaVersion,
  'dataset_id': 'sakina-hadith-test',
  'dataset_version': datasetVersion,
  'generated_at': '2026-12-30T00:00:00.000Z',
  'licences': [testLicence(), testLicence(sourceName: testSourceName2)],
  'records':
      records ??
      [
        // 1: everything the model allows, verified.
        testRecord(id: 'test:1'),
        // 2: no narrator, no chapter, no number, no grade: optional nulls.
        testRecord(
          id: 'test:2',
          text: 'سَطْرٌ تَجْرِيبِيّ آخَر لِلْبَحْث.',
          narrator: null,
          chapter: null,
          number: null,
          grade: null,
          scholar: null,
          status: 'NEEDS_REVIEW',
          verifiedAt: null,
          url: 'https://example.test/hadith/2',
        ),
        // 3: two scholars' rulings, second source, second book.
        testRecord(
          id: 'test:3',
          text: 'نَصٌّ تَجْرِيبِيّ ثَالِث.',
          narrator: 'راوٍ تجريبي ثانٍ',
          book: 'كتاب تجريبي ثانٍ',
          chapter: 'باب تجريبي ثانٍ',
          number: '7',
          grade: 'حكم تجريبي أول',
          scholar: 'عالِم تجريبي أول',
          source: testSourceName2,
          url: 'https://example.test/hadith/3',
          takhrij: 'تخريج تجريبي',
          status: 'NOT_VERIFIED',
          verifiedAt: null,
          rulings: [
            {'grade': 'حكم تجريبي ثانٍ', 'scholar_name': 'عالِم تجريبي ثانٍ'},
          ],
        ),
        // 4: declared truncation, source unreachable.
        testRecord(
          id: 'test:4',
          text: 'نَصٌّ تَجْرِيبِيّ مُخْتَصَر.',
          narrator: null,
          chapter: null,
          number: '9',
          grade: null,
          scholar: null,
          status: 'SOURCE_UNAVAILABLE',
          verifiedAt: null,
          url: 'https://example.test/hadith/4',
          textIsComplete: false,
          truncationNote: 'اختصار تجريبي معلن.',
        ),
        // 5: a chapterless record in the first book, to test chapter order.
        testRecord(
          id: 'test:5',
          text: 'نَصٌّ تَجْرِيبِيّ خَامِس.',
          narrator: 'راوٍ تجريبي',
          chapter: null,
          number: '11',
          url: 'https://example.test/hadith/5',
        ),
        // 6: a grade with no scholar — must be withheld.
        testRecord(
          id: 'test:6',
          text: 'نَصٌّ تَجْرِيبِيّ سَادِس.',
          scholar: null,
          url: 'https://example.test/hadith/6',
        ),
        // 7: a text whose recorded hash does not match — must be withheld.
        testRecord(
          id: 'test:7',
          text: 'نَصٌّ تَجْرِيبِيّ سَابِع.',
          url: 'https://example.test/hadith/7',
          hash: sha256OfText('نص مختلف تمامًا'),
        ),
      ],
  'curated_ids': curatedIds ?? ['test:3', 'test:1'],
};

String testDatasetJson({
  List<Map<String, Object?>>? records,
  List<String>? curatedIds,
  int schemaVersion = 1,
  String datasetVersion = '1.0.0',
}) => jsonEncode(
  testDataset(
    records: records,
    curatedIds: curatedIds,
    schemaVersion: schemaVersion,
    datasetVersion: datasetVersion,
  ),
);

HadithDataset testHadithDataset() =>
    HadithDataset.fromBundle(HadithBundle.fromJson(testDataset()));

/// A single valid record, for tests that only need one.
Hadith testHadith({
  String id = 'test:1',
  String text = 'نَصٌّ تَجْرِيبِيٌّ لِلْاِخْتِبَارِ فَقَط، مَشْ حَدِيث.',
  String? narrator = 'راوٍ تجريبي',
  String? grade = 'حكم تجريبي',
  String? scholar = 'عالِم تجريبي',
  String? chapter = 'باب تجريبي',
  String? number = '1',
  String? takhrij,
  String status = 'VERIFIED',
  String? verifiedAt = '2026-12-30T00:00:00.000Z',
  String? url = 'https://example.test/hadith/1',
  List<HadithRuling> rulings = const [],
  bool textIsComplete = true,
  String? truncationNote,
}) => Hadith.fromJson(
  testRecord(
    id: id,
    text: text,
    narrator: narrator,
    grade: grade,
    scholar: scholar,
    chapter: chapter,
    number: number,
    takhrij: takhrij,
    status: status,
    verifiedAt: verifiedAt,
    url: url,
    rulings: rulings.isEmpty
        ? null
        : [for (final ruling in rulings) ruling.toJson()],
    textIsComplete: textIsComplete,
    truncationNote: truncationNote,
  ),
  'اختبار',
);
