import 'json_reader.dart';

/// One scholar's ruling on one hadith.
///
/// A ruling is never stored without the scholar who gave it, and two
/// scholars' rulings are never merged into one string: each is its own
/// record so the section can show every one with its own attribution.
final class HadithRuling {
  const HadithRuling({required this.grade, required this.scholarName});

  /// The ruling as the source states it, e.g. «صحيح».
  final String grade;

  /// The scholar the source attributes the ruling to.
  final String scholarName;

  bool get isComplete =>
      grade.trim().isNotEmpty && scholarName.trim().isNotEmpty;

  static const Set<String> jsonKeys = {'grade', 'scholar_name'};

  factory HadithRuling.fromJson(Map<String, Object?> json, String where) {
    rejectUnknownKeys(json, jsonKeys, where);
    return HadithRuling(
      grade: readText(json, 'grade', where),
      scholarName: readText(json, 'scholar_name', where),
    );
  }

  Map<String, Object?> toJson() => {
    'grade': grade,
    'scholar_name': scholarName,
  };

  @override
  String toString() => '$grade — $scholarName';
}
