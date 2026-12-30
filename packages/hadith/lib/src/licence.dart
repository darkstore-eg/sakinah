import 'json_reader.dart';
import 'problem.dart';

/// The recorded basis for bundling one source's data inside the app.
///
/// The section may only show records from a source whose licence entry
/// exists in the same dataset, so data can never arrive without the
/// permission it rests on, and removing the entry removes the data.
final class DatasetLicence {
  const DatasetLicence({
    required this.sourceName,
    required this.basis,
    required this.grantedBy,
    required this.grantedOn,
    this.expiresOn,
    this.attribution = '',
  });

  /// The source this covers, matching [Hadith.sourceName] exactly.
  final String sourceName;

  /// What the permission covers, as recorded from the grantor.
  final String basis;

  /// Who stated the permission.
  final String grantedBy;

  /// When it was stated.
  final DateTime grantedOn;

  /// Null means no end date was recorded. A date means the data must be
  /// deleted when it passes.
  final DateTime? expiresOn;

  /// The line the section shows with the data.
  final String attribution;

  static const Set<String> jsonKeys = {
    'source_name',
    'basis',
    'granted_by',
    'granted_on',
    'expires_on',
    'attribution',
  };

  /// True when the licence has a recorded end date that has passed at [now].
  bool hasExpiredAt(DateTime now) {
    final end = expiresOn;
    return end != null && !now.isBefore(end);
  }

  List<HadithProblem> validate() {
    final problems = <HadithProblem>[];
    if (sourceName.trim().isEmpty) {
      problems.add(
        const HadithProblem('licence_source_missing', 'ترخيص بدون اسم مصدر.'),
      );
    }
    if (basis.trim().isEmpty) {
      problems.add(
        HadithProblem(
          'licence_basis_missing',
          'ترخيص «$sourceName» بدون بيان أساس الإذن.',
        ),
      );
    }
    if (grantedBy.trim().isEmpty) {
      problems.add(
        HadithProblem(
          'licence_grantor_missing',
          'ترخيص «$sourceName» بدون ذكر من أعطى الإذن.',
        ),
      );
    }
    return problems;
  }

  factory DatasetLicence.fromJson(Map<String, Object?> json, String where) {
    rejectUnknownKeys(json, jsonKeys, where);
    return DatasetLicence(
      sourceName: readText(json, 'source_name', where),
      basis: readText(json, 'basis', where),
      grantedBy: readText(json, 'granted_by', where),
      grantedOn: readDateTime(json, 'granted_on', where),
      expiresOn: readOptionalDateTime(json, 'expires_on'),
      attribution: readOptionalString(json, 'attribution') ?? '',
    );
  }

  Map<String, Object?> toJson() => {
    'source_name': sourceName,
    'basis': basis,
    'granted_by': grantedBy,
    'granted_on': writeDateTime(grantedOn),
    'expires_on': expiresOn == null ? null : writeDateTime(expiresOn!),
    'attribution': attribution,
  };
}
