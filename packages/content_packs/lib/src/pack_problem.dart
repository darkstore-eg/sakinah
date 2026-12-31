/// What went wrong with a pack, as a value the UI can turn into one
/// sentence.
///
/// The screen never shows an exception's text: a person needs to know
/// whether to retry, to check the connection, or that the file they were
/// served is not the file the catalog described.
library;

enum PackProblem {
  /// The catalog itself could not be read: offline, a timeout, or a page
  /// that is not the JSON file.
  catalogUnreachable,

  /// The catalog arrived but is not a catalog this build understands.
  catalogUnreadable,

  /// The connection dropped, or never opened.
  offline,

  /// The server answered, but not with the file: a 404, a 500, a captive
  /// portal's login page.
  httpStatus,

  /// More bytes than the catalog said the file has.
  tooLarge,

  /// The file is not the size the catalog promised.
  sizeMismatch,

  /// The file is not the bytes the catalog promised.
  checksumMismatch,

  /// The download is a file this build cannot unpack.
  unpackFailed,

  /// The user stopped it.
  cancelled,

  /// The device could not write the file.
  disk,

  /// The on-device registry could not be read or written.
  registry,
}

/// A pack failure with the sentence that goes on screen.
final class PackException implements Exception {
  const PackException(this.problem, this.message, {this.packId});

  final PackProblem problem;

  /// Arabic, ready to show. It says what happened and what the reader can
  /// do, and it never blames them.
  final String message;

  /// The pack this was about, when it was about one.
  final String? packId;

  @override
  String toString() => 'PackException(${problem.name}): $message';
}
