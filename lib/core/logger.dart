import 'package:flutter/foundation.dart';

/// Minimal logger contract that forbids logging tokens, credentials, or answers.
abstract interface class AppLogger {
  void info(String message);
  void warn(String message);
  void error(String message, [Object? error]);
}

/// Debug-only console logger that suppresses output in release builds.
final class DebugAppLogger implements AppLogger {
  const DebugAppLogger();

  @override
  void info(String message) {
    if (kDebugMode) {
      debugPrint('[INFO] $message');
    }
  }

  @override
  void warn(String message) {
    if (kDebugMode) {
      debugPrint('[WARN] $message');
    }
  }

  @override
  void error(String message, [Object? error]) {
    if (kDebugMode) {
      debugPrint('[ERROR] $message${error != null ? ' ($error)' : ''}');
    }
  }
}
