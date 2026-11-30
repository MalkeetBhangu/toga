import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/clock.dart';
import '../core/errors.dart';
import '../domain/session.dart';
import '../repositories/auth_repository.dart';

final class SessionController extends ChangeNotifier {
  SessionController(this._repository, this._clock) {
    _subscription = _repository.sessionChanges.listen(_updateSession);
  }

  final AuthRepository _repository;
  final Clock _clock;
  late final StreamSubscription<Session?> _subscription;
  Timer? _leaseTimer;
  Session? _session;
  String? _error;
  bool _busy = false;
  bool _disposed = false;

  Session? get session => _session;
  String? get error => _error;
  bool get busy => _busy;
  String? get expiredLearnerId => _repository.expiredLearnerId;

  Future<bool> restore() => _run(_repository.restore);

  Future<bool> signIn(String email, String password) =>
      _run(() => _repository.signIn(email, password));

  Future<bool> signInDemo(String learnerId) =>
      _run(() => _repository.signInDemo(learnerId));

  Future<bool> signOut() => _run(_repository.signOut);

  Future<bool> expireSession() => _run(_repository.expireSession);

  void onResume() => _repository.lockIfLeaseExpired();

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_busy || _disposed) return false;

    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      return !_disposed;
    } on AuthException catch (error) {
      _error = error.message;
      if (error.reason == AuthFailureReason.sessionExpired) {
        _leaseTimer?.cancel();
        _leaseTimer = null;
      }
      return false;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _updateSession(Session? session) {
    if (_session != null && session == null && !_busy) {
      _error = 'Your session ended. Sign in again.';
    }
    _session = session;
    _leaseTimer?.cancel();
    if (session != null) {
      _leaseTimer = Timer(
        session.privateAccessUntil.difference(_clock.now()),
        _repository.lockIfLeaseExpired,
      );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _leaseTimer?.cancel();
    unawaited(_subscription.cancel());
    _repository.dispose();
    super.dispose();
  }
}
