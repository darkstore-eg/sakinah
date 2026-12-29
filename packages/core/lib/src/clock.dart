/// Time source, injected so domain logic stays testable.
abstract interface class Clock {
  DateTime now();
}

/// The real wall clock.
final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}
