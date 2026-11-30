import '../../core/clock.dart';
import '../../core/errors.dart';
import '../../core/ids.dart';
import '../../data/remote/api_client.dart';
import '../../data/secure/token_store.dart';
import 'mock_learners.dart';
import 'mock_server_controls.dart';

final class MockAuthServer implements AuthTransport {
  MockAuthServer(
    this._clock,
    this._serverStorage, {
    required bool offline,
    this.controls,
  }) : _offline = offline;

  final Clock _clock;
  final SecureCredentialStorage _serverStorage;
  final bool _offline;
  final MockServerControls? controls;
  final _accessByLearner = <String, String>{};

  String? ownerOfAccessToken(String token) => _accessByLearner.entries
      .where((entry) => entry.value == token)
      .firstOrNull
      ?.key;

  @override
  Future<Map<String, Object?>> post(
    String path,
    Map<String, Object?> body,
  ) async {
    if (_offline || controls?.online == false) {
      throw const AuthException(
        AuthFailureReason.networkUnavailable,
        'The sign-in service is unreachable.',
      );
    }
    await Future<void>.delayed(controls?.latency ?? Duration.zero);
    return switch (path) {
      '/auth/login' => _login(body),
      '/auth/session' => _issue(_findAccount(body['fixtureAccount'])),
      '/auth/refresh' => _refresh(body['refreshToken']),
      _ => throw const AuthException(
        AuthFailureReason.invalidResponse,
        'Unknown mock authentication endpoint.',
      ),
    };
  }

  Future<Map<String, Object?>> _login(Map<String, Object?> body) async {
    // These are synthetic fixture credentials shown by the sample sign-in UI.
    // The account tokens themselves come from the embedded mock-account seed.
    final learnerId = switch (body['email']) {
      'learner-a@example.com' => 'learner_a',
      'learner-b@example.com' => 'learner_b',
      _ => null,
    };
    if (learnerId != null &&
        (body['password'] == 'toga-demo-123' ||
            body['password'] == 'toda-demo-123')) {
      return _issue(_findAccount(learnerId));
    }
    throw const AuthException(
      AuthFailureReason.invalidCredentials,
      'Email or password is incorrect.',
    );
  }

  MockFixtureAccount _findAccount(Object? id) {
    for (final account in mockFixtureAccounts) {
      if (account.learner.id == id) return account;
    }
    throw const AuthException(
      AuthFailureReason.learnerNotFound,
      'This demo learner is unavailable.',
    );
  }

  Future<Map<String, Object?>> _issue(MockFixtureAccount account) async {
    await _serverStorage.write(
      _ticketKey(account.learner.id),
      account.refreshToken,
    );
    return _grant(
      account,
      accessToken: account.accessToken,
      refreshToken: account.refreshToken,
    );
  }

  Future<Map<String, Object?>> _refresh(Object? ticket) async {
    if (controls?.consumeDenyRefresh() == true) {
      throw const AuthException(
        AuthFailureReason.sessionExpired,
        'The mock server denied token refresh.',
      );
    }
    if (ticket is String) {
      for (final account in mockFixtureAccounts) {
        final current = await _serverStorage.read(
          _ticketKey(account.learner.id),
        );
        if (current != ticket) continue;
        if (ticket == account.refreshToken) {
          await _serverStorage.write(
            _ticketKey(account.learner.id),
            account.rotatedRefreshToken,
          );
          return _grant(
            account,
            accessToken: account.rotatedAccessToken,
            refreshToken: account.rotatedRefreshToken,
          );
        }
        if (ticket == account.rotatedRefreshToken) {
          return _grant(
            account,
            accessToken: account.rotatedAccessToken,
            refreshToken: account.rotatedRefreshToken,
          );
        }
      }
    }
    throw const AuthException(
      AuthFailureReason.sessionExpired,
      'Your session ended. Sign in again.',
    );
  }

  Map<String, Object?> _grant(
    MockFixtureAccount account, {
    required String accessToken,
    required String refreshToken,
  }) => {
    'learnerId': account.learner.id,
    'learnerName': account.learner.name,
    'sessionId': 'session-${account.learner.id}',
    'accessToken': _accessByLearner[account.learner.id] = accessToken,
    'refreshToken': refreshToken,
    'privateAccessUntil': _clock
        .now()
        .toUtc()
        .add(const Duration(hours: 24))
        .toIso8601String(),
  };

  String _ticketKey(String learnerId) =>
      Ids.namespacedKey(learnerId, 'mockServerTicket');
}
