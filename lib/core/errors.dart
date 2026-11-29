/// Domain-agnostic error codes for authentication and session lifecycle.
enum AuthFailureReason {
  invalidCredentials,
  learnerNotFound,
  sessionExpired,
  networkUnavailable,
  secureStorageUnavailable,
  invalidResponse,
  staleSessionGeneration,
  unknown,
}

/// Typed exception surfaced by repositories and controllers.
final class AuthException implements Exception {
  const AuthException(this.reason, this.message);

  final AuthFailureReason reason;
  final String message;

  @override
  String toString() => 'AuthException($reason): $message';
}
