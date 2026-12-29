import 'result.dart';

/// A single domain operation: one input, one [Result] output.
abstract interface class UseCase<Out, In> {
  Future<Result<Out>> call(In input);
}
