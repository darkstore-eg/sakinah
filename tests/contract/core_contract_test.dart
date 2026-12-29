// عقد sakina_core — يُنسخ إلى packages/core/test/ عندما تُنشأ الحزمة.
// يعتمد على الأسماء في عقد الواجهات المنشور في الجروب (seq 801).
import 'package:sakina_core/sakina_core.dart';
import 'package:test/test.dart';

void main() {
  group('Result', () {
    test('Ok carries its value', () {
      const Result<int> r = Ok<int>(42);
      expect(r, isA<Ok<int>>());
      expect((r as Ok<int>).value, 42);
    });

    test('Err carries its Failure', () {
      const Result<int> r = Err<int>(ValidationFailure('bad input'));
      expect(r, isA<Err<int>>());
      expect((r as Err<int>).failure, isA<ValidationFailure>());
    });

    test('ValidationFailure keeps its message', () {
      const f = ValidationFailure('bad input');
      expect(f.message, 'bad input');
    });

    test('Failure types are distinct', () {
      expect(const NetworkFailure(), isA<Failure>());
      expect(const StorageFailure(), isA<Failure>());
      expect(const NetworkFailure(), isNot(isA<StorageFailure>()));
    });
  });

  group('Clock', () {
    test('is an interface that can be implemented', () {
      final clock = _FixedClock(DateTime.utc(2026, 12, 29));
      expect(clock.now(), DateTime.utc(2026, 12, 29));
    });
  });
}

class _FixedClock implements Clock {
  _FixedClock(this._now);
  final DateTime _now;
  @override
  DateTime now() => _now;
}
