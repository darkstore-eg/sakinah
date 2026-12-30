/// A single thing wrong with a hadith record or with a whole dataset.
///
/// Problems are the mechanism that keeps bad data off the screen: a record
/// with any problem is withheld instead of displayed, and a problem with no
/// [recordId] rejects the whole dataset. Nothing is "fixed up" silently,
/// because a repaired hadith record is no longer the source's record.
final class HadithProblem {
  const HadithProblem(this.code, this.messageAr, {this.recordId});

  /// Stable machine code, e.g. `grade_without_scholar`.
  final String code;

  /// What is wrong, in Arabic, for the dataset report on screen.
  final String messageAr;

  /// The record this problem belongs to. Null means the problem is with the
  /// dataset itself (schema, duplicate ids, a source with no licence), which
  /// rejects the whole dataset rather than one record.
  final String? recordId;

  bool get isDatasetScoped => recordId == null;

  @override
  String toString() => '${recordId ?? 'dataset'}: $code — $messageAr';
}
