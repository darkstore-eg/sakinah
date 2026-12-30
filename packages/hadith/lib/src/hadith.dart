import 'package:crypto/crypto.dart';

import 'dart:convert';

import 'hadith_ruling.dart';
import 'json_reader.dart';
import 'problem.dart';
import 'verification.dart';

/// One hadith, exactly as its source states it.
///
/// The field names follow the agreed model: id, arabic_text, narrator,
/// book_name, chapter_name, hadith_number, hadith_grade, scholar_name,
/// source_name, source_url, takhrij, language, verification_status,
/// last_verified_at. Optional fields stay null when the source does not
/// provide them; nothing is filled in with a substitute.
///
/// Fields beyond that list exist only to carry a binding rule:
/// [additionalRulings] (when rulings differ, each is shown attributed),
/// [textIsComplete] + [truncationNote] (a truncation must be declared) and
/// [contentSha256] (the text must not be altered after verification).
final class Hadith {
  const Hadith({
    required this.id,
    required this.arabicText,
    required this.bookName,
    required this.sourceName,
    required this.sourceUrl,
    required this.verificationStatus,
    this.narrator,
    this.chapterName,
    this.hadithNumber,
    this.hadithGrade,
    this.scholarName,
    this.takhrij,
    this.language = 'ar',
    this.lastVerifiedAt,
    this.additionalRulings = const <HadithRuling>[],
    this.textIsComplete = true,
    this.truncationNote,
    this.contentSha256,
  });

  final String id;

  /// The Arabic text, verbatim from the source. Never edited, shortened or
  /// paraphrased.
  final String arabicText;

  final String? narrator;
  final String bookName;
  final String? chapterName;
  final String? hadithNumber;

  /// The ruling the source states, if it states one. Never inferred.
  final String? hadithGrade;

  /// The scholar [hadithGrade] belongs to. Required whenever a grade exists.
  final String? scholarName;

  final String sourceName;

  /// The original source link. Required, and HTTPS only.
  final String sourceUrl;

  /// The source's own takhrij text, when it provides one.
  final String? takhrij;

  /// Language of [arabicText].
  final String language;

  final VerificationStatus verificationStatus;

  /// When a human last checked this record against the source. Required for
  /// [VerificationStatus.verified].
  final DateTime? lastVerifiedAt;

  /// Other scholars' rulings, each attributed. Empty when the source gives
  /// a single ruling.
  final List<HadithRuling> additionalRulings;

  /// False when the text shown is not the complete text of the hadith.
  /// A false value must come with [truncationNote].
  final bool textIsComplete;

  /// How the text was shortened, in the source's or the reviewer's words.
  final String? truncationNote;

  /// SHA-256 of [arabicText], as recorded when the dataset was produced.
  /// When present it is checked on load, so an edited text is refused.
  final String? contentSha256;

  static const Set<String> jsonKeys = {
    'id',
    'arabic_text',
    'narrator',
    'book_name',
    'chapter_name',
    'hadith_number',
    'hadith_grade',
    'scholar_name',
    'source_name',
    'source_url',
    'takhrij',
    'language',
    'verification_status',
    'last_verified_at',
    'rulings',
    'text_is_complete',
    'truncation_note',
    'content_sha256',
  };

  /// The rulings this record carries: the primary one (grade + scholar) and
  /// any others, each still attributed to its own scholar.
  List<HadithRuling> get rulings => [
    if (hadithGrade != null && scholarName != null)
      HadithRuling(grade: hadithGrade!, scholarName: scholarName!),
    ...additionalRulings,
  ];

  /// True only when the record was verified and carries the date it was
  /// verified. The UI keys its "verified" badge off this, never off the
  /// presence of a grade.
  bool get isVerified =>
      verificationStatus == VerificationStatus.verified &&
      lastVerifiedAt != null;

  bool get isTruncated => !textIsComplete;

  /// Everything wrong with this record. Any problem withholds it.
  List<HadithProblem> validate() {
    final problems = <HadithProblem>[];
    void add(String code, String message) =>
        problems.add(HadithProblem(code, message, recordId: id));

    if (id.trim().isEmpty) {
      problems.add(const HadithProblem('id_missing', 'معرّف الحديث فاضي.'));
    }
    if (arabicText.trim().isEmpty) {
      add('text_missing', 'نص الحديث فاضي؛ مش بنعرض حديث بدون نصه.');
    }
    if (bookName.trim().isEmpty) {
      add('book_missing', 'اسم الكتاب فاضي؛ التصفح بالكتاب محتاجه.');
    }
    if (sourceName.trim().isEmpty) {
      add('source_name_missing', 'اسم المصدر فاضي.');
    }
    final url = sourceUrl.trim();
    if (url.isEmpty) {
      add('source_url_missing', 'رابط المصدر الأصلي مطلوب مع كل حديث.');
    } else if (!url.startsWith('https://')) {
      add('source_url_not_https', 'رابط المصدر لازم يكون HTTPS.');
    }
    if (language.trim().isEmpty) {
      add('language_missing', 'لغة النص فاضية.');
    }
    if (hadithGrade != null &&
        (scholarName == null || scholarName!.trim().isEmpty)) {
      add(
        'grade_without_scholar',
        'فيه حكم بدون اسم العالم اللي قاله؛ مش بنعرضه من غير صاحبه.',
      );
    }
    if (hadithGrade == null &&
        scholarName != null &&
        scholarName!.trim().isNotEmpty) {
      add('scholar_without_grade', 'فيه اسم عالم بدون الحكم اللي قاله.');
    }
    final seen = <String>{};
    final primaryGrade = hadithGrade?.trim();
    final primaryScholar = scholarName?.trim();
    for (final ruling in additionalRulings) {
      if (!ruling.isComplete) {
        add(
          'ruling_incomplete',
          'حكم إضافي بدون نص الحكم أو بدون اسم العالم اللي قاله.',
        );
        continue;
      }
      final key = '${ruling.grade.trim()}|${ruling.scholarName.trim()}';
      if (!seen.add(key) ||
          (ruling.grade.trim() == primaryGrade &&
              ruling.scholarName.trim() == primaryScholar)) {
        add('ruling_duplicate', 'نفس الحكم ونفس العالم مكرر مرتين.');
      }
    }
    if (!textIsComplete &&
        (truncationNote == null || truncationNote!.trim().isEmpty)) {
      add('truncation_note_missing', 'النص مختصر من غير بيان موضع الاختصار.');
    }
    if (textIsComplete &&
        truncationNote != null &&
        truncationNote!.trim().isNotEmpty) {
      add(
        'truncation_note_without_truncation',
        'فيه ملاحظة اختصار والنص مكتمل؛ البيانات متناقضة.',
      );
    }
    if (verificationStatus == VerificationStatus.verified &&
        lastVerifiedAt == null) {
      add(
        'verified_without_date',
        'حالة التحقق «مُتحقَّق منه» من غير تاريخ تحقق.',
      );
    }
    final hash = contentSha256?.trim();
    if (hash != null && hash.isNotEmpty) {
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
        add('content_sha256_malformed', 'بصمة النص مش SHA-256 سليم.');
      } else if (hash != sha256OfText(arabicText)) {
        add(
          'content_sha256_mismatch',
          'بصمة النص مش مطابقة للنص المحفوظ: النص اتغيّر بعد التحقق.',
        );
      }
    }
    return problems;
  }

  factory Hadith.fromJson(Map<String, Object?> json, String where) {
    rejectUnknownKeys(json, jsonKeys, where);
    final id = readText(json, 'id', where);
    final recordWhere = '$where[$id]';
    final status = VerificationStatus.fromWire(
      readText(json, 'verification_status', recordWhere),
    );
    final rulingsJson = json['rulings'];
    final rulings = <HadithRuling>[];
    if (rulingsJson != null) {
      final list = readList(rulingsJson, '$recordWhere.rulings');
      for (var i = 0; i < list.length; i++) {
        rulings.add(
          HadithRuling.fromJson(
            readObject(list[i], '$recordWhere.rulings[$i]'),
            '$recordWhere.rulings[$i]',
          ),
        );
      }
    }
    return Hadith(
      id: id,
      arabicText: readText(json, 'arabic_text', recordWhere),
      narrator: readOptionalString(json, 'narrator'),
      bookName: readText(json, 'book_name', recordWhere),
      chapterName: readOptionalString(json, 'chapter_name'),
      hadithNumber: readOptionalString(json, 'hadith_number'),
      hadithGrade: readOptionalString(json, 'hadith_grade'),
      scholarName: readOptionalString(json, 'scholar_name'),
      sourceName: readText(json, 'source_name', recordWhere),
      sourceUrl: readText(json, 'source_url', recordWhere),
      takhrij: readOptionalString(json, 'takhrij'),
      language: readText(json, 'language', recordWhere),
      verificationStatus: status,
      lastVerifiedAt: readOptionalDateTime(json, 'last_verified_at'),
      additionalRulings: List<HadithRuling>.unmodifiable(rulings),
      textIsComplete: readOptionalBool(
        json,
        'text_is_complete',
        fallback: true,
      ),
      truncationNote: readOptionalString(json, 'truncation_note'),
      contentSha256: readOptionalString(json, 'content_sha256'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'arabic_text': arabicText,
    'narrator': narrator,
    'book_name': bookName,
    'chapter_name': chapterName,
    'hadith_number': hadithNumber,
    'hadith_grade': hadithGrade,
    'scholar_name': scholarName,
    'source_name': sourceName,
    'source_url': sourceUrl,
    'takhrij': takhrij,
    'language': language,
    'verification_status': verificationStatus.wireName,
    'last_verified_at': lastVerifiedAt == null
        ? null
        : writeDateTime(lastVerifiedAt!),
    if (additionalRulings.isNotEmpty)
      'rulings': [for (final ruling in additionalRulings) ruling.toJson()],
    'text_is_complete': textIsComplete,
    'truncation_note': truncationNote,
    'content_sha256': contentSha256,
  };

  @override
  String toString() => 'Hadith($id, $sourceName)';
}

/// SHA-256 of the Arabic text, hex. The dataset records this so an edited
/// text is detectable, which is what the no-alteration condition needs.
String sha256OfText(String text) =>
    sha256.convert(utf8.encode(text)).toString();
