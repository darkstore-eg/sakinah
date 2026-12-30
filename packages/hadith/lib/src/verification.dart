/// What the app actually knows about a record's text, attribution and source.
///
/// The states are the four the specification names. A record is only ever
/// presented as verified when it is [verified] *and* carries the date it was
/// checked; every other state is shown as itself, never rounded up.
enum VerificationStatus {
  verified('VERIFIED', 'مُتحقَّق منه'),
  needsReview('NEEDS_REVIEW', 'قيد المراجعة'),
  sourceUnavailable('SOURCE_UNAVAILABLE', 'المصدر غير متاح'),
  notVerified('NOT_VERIFIED', 'غير متحقَّق منه');

  const VerificationStatus(this.wireName, this.labelAr);

  /// The exact token used in the dataset JSON.
  final String wireName;

  /// The Arabic label the section shows.
  final String labelAr;

  static VerificationStatus fromWire(String value) {
    for (final status in values) {
      if (status.wireName == value) return status;
    }
    throw FormatException('verification_status غير معروف: $value');
  }
}
