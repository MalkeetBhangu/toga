import 'package:toga/core/clock.dart';
import 'package:toga/data/secure/token_store.dart';

final class TestClock implements Clock {
  DateTime time = DateTime.utc(2026, 11, 28);

  @override
  DateTime now() => time;
}

final class InMemoryCredentialStorage implements SecureCredentialStorage {
  final values = <String, String>{};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
