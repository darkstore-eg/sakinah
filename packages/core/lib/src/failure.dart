/// A domain-level failure.
///
/// Data-layer errors (network, database, parsing) are mapped to a [Failure]
/// before they cross into the domain, so the UI never sees raw exceptions
/// from infrastructure.
sealed class Failure {
  const Failure(this.message);

  /// Human-readable detail for logs and diagnostics. Never shown verbatim
  /// to the user; presentation maps failures to localized text.
  final String message;

  @override
  String toString() => '$runtimeType($message)';
}

/// The requested data is not available (offline, not downloaded yet).
final class UnavailableFailure extends Failure {
  const UnavailableFailure([super.message = 'unavailable']);
}

/// Stored or received data could not be parsed or failed validation.
final class InvalidDataFailure extends Failure {
  const InvalidDataFailure([super.message = 'invalid data']);
}

/// Anything not covered above. Prefer a specific subtype when adding one.
final class UnexpectedFailure extends Failure {
  const UnexpectedFailure([super.message = 'unexpected']);
}

/// A network call failed or could not be made.
final class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'network']);
}

/// Local storage could not be read or written.
final class StorageFailure extends Failure {
  const StorageFailure([super.message = 'storage']);
}

/// Input or received data failed validation; [message] says why.
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}
