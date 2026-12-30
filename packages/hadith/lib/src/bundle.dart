import 'dart:convert';

import 'dataset_version.dart';
import 'hadith.dart';
import 'json_reader.dart';
import 'licence.dart';
import 'problem.dart';

/// A versioned dataset of hadith records plus the licences it rests on.
///
/// The bundle is the unit of install, replacement and deletion: replacing
/// the dataset replaces every record at once, and deleting it removes every
/// record at once. There is no per-record editing anywhere, because an
/// edited record would no longer be the source's record.
final class HadithBundle {
  const HadithBundle({
    required this.datasetId,
    required this.datasetVersion,
    required this.generatedAt,
    required this.licences,
    required this.records,
    this.curatedIds = const <String>[],
    this.schemaVersion = currentSchemaVersion,
  });

  /// The only schema this build reads. A different number is refused rather
  /// than guessed at.
  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final String datasetId;
  final String datasetVersion;
  final DateTime generatedAt;
  final List<DatasetLicence> licences;
  final List<Hadith> records;

  /// Ids of the curated selection («المختارة»), in the order the dataset
  /// lists them. Curated is part of the dataset; the user's own saved list
  /// is separate and stays on the device.
  final List<String> curatedIds;

  static const Set<String> jsonKeys = {
    'schema_version',
    'dataset_id',
    'dataset_version',
    'generated_at',
    'licences',
    'records',
    'curated_ids',
  };

  DatasetVersion get version => DatasetVersion.parse(datasetVersion);

  /// Every problem with the bundle: dataset-scoped ones reject the whole
  /// file, record-scoped ones withhold that record only.
  List<HadithProblem> validate() {
    final problems = <HadithProblem>[];

    if (schemaVersion != currentSchemaVersion) {
      problems.add(
        HadithProblem(
          'schema_unsupported',
          'نسخة صيغة البيانات $schemaVersion مش مقروءة؛ '
              'النسخة المدعومة $currentSchemaVersion.',
        ),
      );
    }
    if (datasetId.trim().isEmpty) {
      problems.add(
        const HadithProblem('dataset_id_missing', 'البيانات بدون معرّف حزمة.'),
      );
    }
    if (DatasetVersion.tryParse(datasetVersion) == null) {
      problems.add(
        HadithProblem(
          'dataset_version_invalid',
          'إصدار البيانات «$datasetVersion» مش على صيغة major.minor.patch.',
        ),
      );
    }

    final licenceBySource = <String, DatasetLicence>{};
    for (final licence in licences) {
      problems.addAll(licence.validate());
      if (licenceBySource.containsKey(licence.sourceName)) {
        problems.add(
          HadithProblem(
            'licence_duplicate',
            'ترخيص مكرر للمصدر «${licence.sourceName}».',
          ),
        );
      }
      licenceBySource[licence.sourceName] = licence;
    }

    final seenIds = <String>{};
    for (final record in records) {
      problems.addAll(record.validate());
      if (!seenIds.add(record.id)) {
        problems.add(
          HadithProblem(
            'record_id_duplicate',
            'معرّف حديث مكرر: ${record.id}.',
            recordId: record.id,
          ),
        );
      }
      if (!licenceBySource.containsKey(record.sourceName)) {
        problems.add(
          HadithProblem(
            'record_source_unlicensed',
            'المصدر «${record.sourceName}» مالوش ترخيص في نفس البيانات؛ '
                'مش بنضمّن بيانات مصدر بدون إذنه.',
            recordId: record.id,
          ),
        );
      }
    }

    final knownIds = records.map((record) => record.id).toSet();
    for (final id in curatedIds) {
      if (!knownIds.contains(id)) {
        problems.add(
          HadithProblem(
            'curated_id_unknown',
            'المختارة بتشاور على حديث مش موجود: $id.',
            recordId: id,
          ),
        );
      }
    }
    return problems;
  }

  factory HadithBundle.fromJson(Map<String, Object?> json) {
    rejectUnknownKeys(json, jsonKeys, 'الحزمة');
    final schemaVersion = readInt(json, 'schema_version', 'الحزمة');
    final licencesJson = readList(json['licences'], 'الحزمة.licences');
    final recordsJson = readList(json['records'], 'الحزمة.records');
    final curatedJson = json['curated_ids'] == null
        ? const <Object?>[]
        : readList(json['curated_ids'], 'الحزمة.curated_ids');
    return HadithBundle(
      schemaVersion: schemaVersion,
      datasetId: readText(json, 'dataset_id', 'الحزمة'),
      datasetVersion: readText(json, 'dataset_version', 'الحزمة'),
      generatedAt: readDateTime(json, 'generated_at', 'الحزمة'),
      licences: List<DatasetLicence>.unmodifiable([
        for (var i = 0; i < licencesJson.length; i++)
          DatasetLicence.fromJson(
            readObject(licencesJson[i], 'الحزمة.licences[$i]'),
            'الحزمة.licences[$i]',
          ),
      ]),
      records: List<Hadith>.unmodifiable([
        for (var i = 0; i < recordsJson.length; i++)
          Hadith.fromJson(
            readObject(recordsJson[i], 'الحزمة.records[$i]'),
            'الحزمة.records[$i]',
          ),
      ]),
      curatedIds: List<String>.unmodifiable([
        for (var i = 0; i < curatedJson.length; i++)
          curatedJson[i] is String
              ? curatedJson[i]! as String
              : throw FormatException('الحزمة.curated_ids[$i]: متوقع نص'),
      ]),
    );
  }

  factory HadithBundle.fromJsonString(String raw) =>
      HadithBundle.fromJson(decodeDatasetJson(raw));

  Map<String, Object?> toJson() => {
    'schema_version': schemaVersion,
    'dataset_id': datasetId,
    'dataset_version': datasetVersion,
    'generated_at': writeDateTime(generatedAt),
    'licences': [for (final licence in licences) licence.toJson()],
    'records': [for (final record in records) record.toJson()],
    'curated_ids': curatedIds,
  };

  String toJsonString() => jsonEncode(toJson());
}

/// A dataset that cannot be used at all. Carries every problem found, so a
/// report can say what is wrong instead of only that something is.
final class HadithDatasetException implements Exception {
  const HadithDatasetException(this.problems);

  final List<HadithProblem> problems;

  String get summaryAr =>
      problems.map((problem) => problem.messageAr).join(' ');

  @override
  String toString() => 'HadithDatasetException: $summaryAr';
}
