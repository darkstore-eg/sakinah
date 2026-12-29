/// A Semantic Versioning 2.0.0 version.
///
/// Build metadata is accepted and ignored for precedence, as the spec
/// requires. Core components are [BigInt] so arbitrarily large numeric
/// components compare correctly instead of overflowing.
final class SemanticVersion implements Comparable<SemanticVersion> {
  const SemanticVersion._(this.core, this.preRelease, this.build);

  /// Parses [value], or returns null when it is not valid SemVer 2.0.0.
  static SemanticVersion? tryParse(Object? value) {
    if (value is! String) return null;
    final match = _pattern.matchAsPrefix(value);
    if (match == null || match.end != value.length) return null;
    return SemanticVersion._(
      [for (var i = 1; i <= 3; i++) BigInt.parse(match[i]!)],
      match[4]?.split('.') ?? const [],
      match[5] ?? '',
    );
  }

  static final _pattern = RegExp(
    r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)'
    r'(?:-((?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*)'
    r'(?:\.(?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*))*))?'
    r'(?:\+([0-9a-zA-Z-]+(?:\.[0-9a-zA-Z-]+)*))?$',
  );

  /// Major, minor, patch.
  final List<BigInt> core;

  /// Dot-separated pre-release identifiers; empty for a release.
  final List<String> preRelease;

  /// Build metadata after `+`, without the plus; empty when absent.
  /// Kept so [toString] round-trips, but ignored for precedence.
  final String build;

  @override
  int compareTo(SemanticVersion other) {
    for (var i = 0; i < 3; i++) {
      final c = core[i].compareTo(other.core[i]);
      if (c != 0) return c;
    }
    // A release outranks any of its pre-releases.
    if (preRelease.isEmpty || other.preRelease.isEmpty) {
      return (preRelease.isEmpty ? 1 : 0) - (other.preRelease.isEmpty ? 1 : 0);
    }
    final shared = preRelease.length < other.preRelease.length
        ? preRelease.length
        : other.preRelease.length;
    for (var i = 0; i < shared; i++) {
      final a = BigInt.tryParse(preRelease[i]);
      final b = BigInt.tryParse(other.preRelease[i]);
      final int c;
      if (a != null && b != null) {
        c = a.compareTo(b);
      } else if (a != null || b != null) {
        c = a != null ? -1 : 1; // Numeric ranks below alphanumeric.
      } else {
        c = preRelease[i].compareTo(other.preRelease[i]);
      }
      if (c != 0) return c;
    }
    return preRelease.length.compareTo(other.preRelease.length);
  }

  /// Exact identity, build metadata included: `1.0.0+1 != 1.0.0`.
  /// Precedence is [compareTo], which ignores build metadata, so two
  /// versions can be unequal here yet compare equal there.
  @override
  bool operator ==(Object other) =>
      other is SemanticVersion &&
      core[0] == other.core[0] &&
      core[1] == other.core[1] &&
      core[2] == other.core[2] &&
      _listEquals(preRelease, other.preRelease) &&
      build == other.build;

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(core[0], core[1], core[2], Object.hashAll(preRelease), build);

  @override
  String toString() =>
      '${core.join('.')}'
      '${preRelease.isEmpty ? '' : '-${preRelease.join('.')}'}'
      '${build.isEmpty ? '' : '+$build'}';
}
