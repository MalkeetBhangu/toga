/// Injectable clock abstraction so time-dependent logic is deterministic in tests.
abstract interface class Clock {
  /// Returns the current timestamp.
  DateTime now();
}

/// Default production clock backed by [DateTime.now].
final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}
