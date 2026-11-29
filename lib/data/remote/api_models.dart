import '../../core/errors.dart';
import '../../domain/learner.dart';
import '../../domain/session.dart';

final class AuthGrant {
  const AuthGrant({
    required this.session,
    required this.accessToken,
    required this.refreshToken,
  });

  final Session session;
  final String accessToken;
  final String refreshToken;

  factory AuthGrant.fromJson(Map<String, Object?> json) {
    return AuthGrant(
      session: decodeSession(json),
      accessToken: requiredAuthString(json, 'accessToken'),
      refreshToken: requiredAuthString(json, 'refreshToken'),
    );
  }
}

Session decodeSession(Map<String, Object?> json) {
  final id = requiredAuthString(json, 'learnerId');
  final sessionId = json['sessionId'] ?? 'session-$id';
  final expires = DateTime.tryParse(
    requiredAuthString(json, 'privateAccessUntil'),
  );
  if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id) ||
      sessionId is! String ||
      !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(sessionId) ||
      expires == null ||
      !expires.isUtc) {
    throw const AuthException(
      AuthFailureReason.invalidResponse,
      'Invalid session response.',
    );
  }

  return Session(
    learner: Learner(id: id, name: requiredAuthString(json, 'learnerName')),
    privateAccessUntil: expires,
    id: sessionId,
  );
}

String requiredAuthString(Map<String, Object?> json, String field) {
  final value = json[field];
  if (value is! String || value.trim().isEmpty) {
    throw const AuthException(
      AuthFailureReason.invalidResponse,
      'Invalid session response.',
    );
  }
  return value;
}
