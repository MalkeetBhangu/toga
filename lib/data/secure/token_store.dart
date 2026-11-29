import 'dart:convert';

import '../../core/errors.dart';
import '../../domain/session.dart';
import '../remote/api_models.dart';

abstract interface class SecureCredentialStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

final class StoredSession {
  const StoredSession({required this.session, required this.refreshToken});

  final Session session;
  final String refreshToken;
}

final class TokenStore {
  TokenStore(this._storage);

  static const _key = 'toga.auth.active_session.v1';
  final SecureCredentialStorage _storage;

  Future<StoredSession?> read() async {
    final record = await _storage.read(_key);
    if (record == null) return null;

    try {
      final json = jsonDecode(record);
      if (json is! Map<String, Object?>) throw const FormatException();
      return StoredSession(
        session: decodeSession(json),
        refreshToken: requiredAuthString(json, 'refreshToken'),
      );
    } on FormatException {
      throw const AuthException(
        AuthFailureReason.secureStorageUnavailable,
        'The saved session cannot be read.',
      );
    } on AuthException {
      throw const AuthException(
        AuthFailureReason.secureStorageUnavailable,
        'The saved session cannot be read.',
      );
    }
  }

  Future<void> write(StoredSession record) => _storage.write(
    _key,
    jsonEncode({
      'learnerId': record.session.learner.id,
      'learnerName': record.session.learner.name,
      if (record.session.id.isNotEmpty) 'sessionId': record.session.id,
      'privateAccessUntil': record.session.privateAccessUntil.toIso8601String(),
      'refreshToken': record.refreshToken,
    }),
  );

  Future<void> clear() => _storage.delete(_key);
}
