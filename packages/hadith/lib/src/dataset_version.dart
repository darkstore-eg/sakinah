/// The version of a bundled dataset: `major.minor.patch`.
///
/// A dataset is replaced wholesale, so its version is the only thing that
/// says which one is installed. Comparison is numeric, never lexical, so
/// `1.10.0` is newer than `1.9.0`.
final class DatasetVersion implements Comparable<DatasetVersion> {
  const DatasetVersion(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  static final RegExp _pattern = RegExp(r'^(\d+)\.(\d+)\.(\d+)$');

  static DatasetVersion parse(String value) {
    final match = _pattern.firstMatch(value.trim());
    if (match == null) {
      throw FormatException('إصدار بيانات غير صالح: $value');
    }
    return DatasetVersion(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }

  static DatasetVersion? tryParse(String value) {
    try {
      return parse(value);
    } on FormatException {
      return null;
    }
  }

  @override
  int compareTo(DatasetVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator >(DatasetVersion other) => compareTo(other) > 0;
  bool operator <(DatasetVersion other) => compareTo(other) < 0;
  bool operator >=(DatasetVersion other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is DatasetVersion &&
      other.major == major &&
      other.minor == minor &&
      other.patch == patch;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}
