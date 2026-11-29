import 'dart:async';

import '../../core/errors.dart';
import 'api_models.dart';

abstract interface class AuthTransport {
  Future<Map<String, Object?>> post(String path, Map<String, Object?> body);
}

final class AuthApiClient {
  AuthApiClient(this._transport, {this.timeout = const Duration(seconds: 5)});

  final AuthTransport _transport;
  final Duration timeout;

  Future<AuthGrant> signIn(String email, String password) =>
      _post('/auth/login', {'email': email, 'password': password});

  Future<AuthGrant> signInDemo(String learnerId) =>
      _post('/auth/session', {'fixtureAccount': learnerId});

  Future<AuthGrant> refresh(String refreshToken) =>
      _post('/auth/refresh', {'refreshToken': refreshToken});

  Future<AuthGrant> _post(String path, Map<String, Object?> body) async {
    try {
      return AuthGrant.fromJson(
        await _transport.post(path, body).timeout(timeout),
      );
    } on TimeoutException {
      throw const AuthException(
        AuthFailureReason.networkUnavailable,
        'The sign-in service is unreachable.',
      );
    }
  }
}
