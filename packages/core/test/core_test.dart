import 'package:sakina_core/core.dart';
import 'package:test/test.dart';

void main() {
  group('Result', () {
    test('Success maps and folds to the value', () {
      const result = Success<int>(2);
      expect(result.isSuccess, isTrue);
      expect(
        result
            .map((v) => v * 3)
            .fold(onSuccess: (v) => v, onFailure: (_) => -1),
        6,
      );
    });

    test('Err passes the failure through map untouched', () {
      const result = Err<int>(UnavailableFailure('offline'));
      final mapped = result.map((v) => v * 3);
      expect(mapped.isFailure, isTrue);
      expect(
        mapped.fold(onSuccess: (_) => 'ok', onFailure: (f) => f.message),
        'offline',
      );
    });
  });
}
