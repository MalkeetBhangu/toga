import 'dart:async';

import '../core/clock.dart';
import '../core/errors.dart';
import '../data/remote/api_client.dart';
import '../data/remote/api_models.dart';
import '../data/secure/token_store.dart';
import '../domain/session.dart';

final class AuthRepository {
  AuthRepository({
    required AuthApiClient api,
    required TokenStore tokens,
    required Clock clock,
  }) : _api = api,
       _tokens = tokens,
       _clock = clock;

  static const offlineLease = Duration(hours: 24);

  final AuthApiClient _api;
  final TokenStore _tokens;
  final Clock _clock;
  final _changes = StreamController<Session?>.broadcast(sync: true);
  Future<void> _storageTail = Future<void>.value();
  Future<void>? _refreshInFlight;
  Session? _session;
  String? _accessToken;
  int _generation = 0;
  int _tokenGeneration = 0;
  String? _expiredLearnerId;
  bool _sessionLocked = false;

  Stream<Session?> get sessionChanges => _changes.stream;
  String? get expiredLearnerId => _expiredLearnerId;

  Future<void> signIn(String email, String password) =>
      _authenticate(() => _api.signIn(email.trim(), password));

  Future<void> signInDemo(String learnerId) => _authenticate(
    () => _api.signInDemo(learnerId),
    expectedLearner: learnerId,
  );

  Future<void> _authenticate(
    Future<AuthGrant> Function() request, {
    String? expectedLearner,
  }) async {
    final generation = _invalidate();
    await _serialize(_tokens.clear);
    _requireCurrent(generation);
    await _persist(
      await request(),
      generation,
      expectedLearner: expectedLearner,
    );
  }

  Future<void> restore() async {
    final generation = _invalidate();
    final record = await _serialize(_tokens.read);
    _requireCurrent(generation);
    if (record == null) return;
    if (!record.session.allowsPrivateAccessAt(_clock.now())) {
      _expiredLearnerId = record.session.learner.id;
      await signOut();
      throw _expired;
    }

    try {
      await _persist(
        await _api.refresh(record.refreshToken),
        generation,
        expectedLearner: record.session.learner.id,
      );
    } on AuthException catch (error) {
      _requireCurrent(generation);
      if (error.reason == AuthFailureReason.networkUnavailable &&
          _allowsOffline(record.session)) {
        _publish(record.session.copyWith(isOffline: true));
        return;
      }
      if (error.reason == AuthFailureReason.networkUnavailable &&
          !record.session.allowsPrivateAccessAt(_clock.now())) {
        _expiredLearnerId = record.session.learner.id;
        await signOut();
        throw _expired;
      }
      if (error.reason == AuthFailureReason.sessionExpired) {
        _expiredLearnerId = record.session.learner.id;
        await signOut();
        throw _expired;
      }
      if (error.reason != AuthFailureReason.networkUnavailable) {
        _expiredLearnerId = record.session.learner.id;
        await signOut();
      }
      rethrow;
    }
  }

  Future<void> signOut() {
    _invalidate();
    return _serialize(_tokens.clear);
  }

  Future<void> expireSession() async {
    final learnerId = _session?.learner.id;
    if (learnerId == null) return;
    _expiredLearnerId = learnerId;
    _generation++;
    _accessToken = null;
    _refreshInFlight = null;
    _sessionLocked = true;
    _publish(null);
    await _serialize(_tokens.clear);
    throw _expired;
  }

  void lockIfLeaseExpired() {
    final session = _session;
    if (session != null && !_allowsOffline(session)) {
      _expiredLearnerId = session.learner.id;
      lock();
    }
  }

  void lock() => _invalidate();

  /// Sends a protected request, refreshing on the first 401 only.
  Future<T> withAuthentication<T>(
    Future<T> Function(String token) send, {
    String? expectedLearnerId,
  }) async {
    if (_sessionLocked) throw _expired;
    lockIfLeaseExpired();
    final session = _session;
    if (session == null) throw _expired;
    if (expectedLearnerId != null && session.learner.id != expectedLearnerId) {
      throw const AuthException(
        AuthFailureReason.staleSessionGeneration,
        'The learner session changed.',
      );
    }

    final generation = _generation;
    if (_accessToken == null) await _refresh(generation, session.learner.id);
    _requireCurrent(generation);
    final tokenGeneration = _tokenGeneration;

    try {
      final result = await send(_accessToken!);
      _requireCurrent(generation);
      return result;
    } on AuthException catch (error) {
      _requireCurrent(generation);
      if (error.reason != AuthFailureReason.sessionExpired) rethrow;
    }

    if (tokenGeneration == _tokenGeneration) {
      await _refresh(generation, session.learner.id);
    }
    _requireCurrent(generation);
    final result = await send(_accessToken!);
    _requireCurrent(generation);
    return result;
  }

  Future<void> _refresh(int generation, String learnerId) {
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight;

    final refresh = _renew(generation, learnerId).whenComplete(() {
      if (generation == _generation) _refreshInFlight = null;
    });
    _refreshInFlight = refresh;
    return refresh;
  }

  Future<void> _renew(int generation, String learnerId) async {
    try {
      final record = await _serialize(_tokens.read);
      _requireCurrent(generation);
      if (record == null || record.session.learner.id != learnerId) {
        throw _expired;
      }
      await _persist(
        await _api.refresh(record.refreshToken),
        generation,
        expectedLearner: learnerId,
      );
    } on AuthException catch (error) {
      _requireCurrent(generation);
      final session = _session;
      if (_accessToken == null &&
          error.reason == AuthFailureReason.networkUnavailable &&
          session != null &&
          _allowsOffline(session)) {
        rethrow;
      }
      _expiredLearnerId = session?.learner.id;
      await signOut();
      throw _expired;
    }
  }

  Future<void> _persist(
    AuthGrant grant,
    int generation, {
    String? expectedLearner,
  }) async {
    _requireCurrent(generation);
    final session = grant.session;
    if (expectedLearner != null && session.learner.id != expectedLearner) {
      throw const AuthException(
        AuthFailureReason.invalidResponse,
        'The service returned a different learner.',
      );
    }
    if (!_allowsOffline(session)) {
      throw const AuthException(
        AuthFailureReason.invalidResponse,
        'The service returned an invalid offline lease.',
      );
    }

    await _serialize(() async {
      _requireCurrent(generation);
      await _tokens.write(
        StoredSession(session: session, refreshToken: grant.refreshToken),
      );
      _requireCurrent(generation);
      _accessToken = grant.accessToken;
      _expiredLearnerId = null;
      _tokenGeneration++;
      _publish(session);
    });
  }

  bool _allowsOffline(Session session) {
    final now = _clock.now();
    return session.allowsPrivateAccessAt(now) &&
        !session.privateAccessUntil.isAfter(now.add(offlineLease));
  }

  int _invalidate() {
    _generation++;
    _accessToken = null;
    _refreshInFlight = null;
    _sessionLocked = false;
    if (_session != null) _publish(null);
    return _generation;
  }

  void _requireCurrent(int generation) {
    if (_generation != generation) {
      throw const AuthException(
        AuthFailureReason.staleSessionGeneration,
        'The learner session changed.',
      );
    }
  }

  void _publish(Session? session) {
    _session = session;
    _changes.add(session);
  }

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _storageTail.then((_) => action());
    _storageTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  void dispose() {
    _generation++;
    _accessToken = null;
    _session = null;
    unawaited(_changes.close());
  }

  static const _expired = AuthException(
    AuthFailureReason.sessionExpired,
    'Your session ended. Sign in again.',
  );
}
