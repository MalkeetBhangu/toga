import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/secure/token_store.dart';

enum MockServerScenario {
  none,
  succeed,
  expireToken,
  serverBusy,
  rateLimit,
  timeout,
  loseResponseAfterCommit,
  staleContent,
  malformedResponse,
  invalidRequest,
  denyRefresh,
}

enum MockFaultFrequency {
  next1('Next 1', 1),
  next2('Next 2', 2),
  next3('Next 3', 3),
  always('Always', null);

  const MockFaultFrequency(this.label, this.count);
  final String label;
  final int? count;
}

final class MockServerControls extends ChangeNotifier {
  MockServerControls({SecureCredentialStorage? storage}) : _storage = storage;

  static const _scenarioKey = 'toga.mock.server.scenario.v1';
  static const _settingsKey = 'toga.mock.server.settings.v1';

  final SecureCredentialStorage? _storage;
  MockServerScenario _scenario = MockServerScenario.none;
  MockFaultFrequency _frequency = MockFaultFrequency.next1;
  int? _remaining;
  bool _online = true;
  bool _slow = false;
  int _revision = 1;
  Duration _clockOffset = Duration.zero;
  final Set<String> _lostResponseKeys = {};
  final Set<String> _expiredAccessTokens = {};
  bool _denyRefreshPending = false;
  Future<void> _writeTail = Future<void>.value();

  MockServerScenario get scenario => _scenario;
  MockFaultFrequency get frequency => _frequency;
  int? get remaining => _remaining;
  bool get online => _online;
  bool get slow => _slow;
  int get revision => _revision;
  Duration get clockOffset => _clockOffset;
  Duration get latency =>
      _slow ? const Duration(seconds: 4) : const Duration(milliseconds: 30);

  String get activeFaultSummary {
    if (_scenario == MockServerScenario.none) {
      return 'Active: none';
    }
    if (_scenario == MockServerScenario.denyRefresh && _remaining == 0) {
      return 'Applied: ${_scenario.label}';
    }
    final count = _remaining == null ? 'always' : 'x$_remaining remaining';
    return 'Active: ${_scenario.label} $count';
  }

  Future<void> restore() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      final legacy = await storage.read(_scenarioKey);
      final scenarioRecord = MockServerScenario.values
          .where((item) => item.name == legacy)
          .firstOrNull;
      if (scenarioRecord != null) _scenario = scenarioRecord;
      final encoded = await storage.read(_settingsKey);
      if (encoded != null) {
        final json = jsonDecode(encoded);
        if (json is Map<String, Object?>) {
          _scenario =
              _enumByName(MockServerScenario.values, json['scenario']) ??
              _scenario;
          _frequency =
              _enumByName(MockFaultFrequency.values, json['frequency']) ??
              _frequency;
          final remaining = json['remaining'];
          _remaining = remaining is int && remaining >= 0
              ? remaining
              : _frequency.count;
          _online = json['online'] is bool ? json['online']! as bool : true;
          _slow = json['slow'] is bool ? json['slow']! as bool : false;
          final revision = json['revision'];
          _revision = revision == 2 ? 2 : 1;
          final offset = json['clockOffsetSeconds'];
          _clockOffset = offset is int
              ? Duration(seconds: offset)
              : Duration.zero;
        }
      } else if (_scenario != MockServerScenario.none) {
        _remaining = null;
      }
      notifyListeners();
    } on Exception {
      // Mock controls remain usable for this run if secure storage is unavailable.
    }
  }

  void select(MockServerScenario scenario) {
    if (_scenario == scenario) return;
    _scenario = scenario;
    _remaining = scenario == MockServerScenario.none ? null : _frequency.count;
    _lostResponseKeys.clear();
    _expiredAccessTokens.clear();
    _denyRefreshPending = scenario == MockServerScenario.denyRefresh;
    _persist();
    notifyListeners();
  }

  void setFrequency(MockFaultFrequency frequency) {
    if (_frequency == frequency) return;
    _frequency = frequency;
    if (_scenario != MockServerScenario.none) {
      _remaining = frequency.count;
    }
    _persist();
    notifyListeners();
  }

  void setOnline(bool value) {
    if (_online == value) return;
    _online = value;
    _persist();
    notifyListeners();
  }

  void setSlow(bool value) {
    if (_slow == value) return;
    _slow = value;
    _persist();
    notifyListeners();
  }

  void setRevision(int value) {
    final revision = value == 2 ? 2 : 1;
    if (_revision == revision) return;
    _revision = revision;
    _persist();
    notifyListeners();
  }

  void advanceClock(Duration amount) {
    _clockOffset += amount;
    _persist();
    notifyListeners();
  }

  void resetClock() {
    if (_clockOffset == Duration.zero) return;
    _clockOffset = Duration.zero;
    _persist();
    notifyListeners();
  }

  bool consume(MockServerScenario scenario) {
    if (_scenario != scenario || _remaining == 0) return false;
    if (_remaining != null) {
      _remaining = _remaining! - 1;
      if (_remaining == 0) _scenario = MockServerScenario.none;
    }
    _persist();
    notifyListeners();
    return true;
  }

  bool simulateExpiredToken(String token) {
    if (_scenario == MockServerScenario.denyRefresh) {
      if (!_expiredAccessTokens.add(token)) return false;
      _denyRefreshPending = true;
      return true;
    }
    if (_scenario != MockServerScenario.expireToken ||
        !_expiredAccessTokens.add(token)) {
      return false;
    }
    return consume(MockServerScenario.expireToken);
  }

  bool consumeDenyRefresh() {
    if (!_denyRefreshPending) return false;
    _denyRefreshPending = false;
    if (_scenario != MockServerScenario.denyRefresh || _remaining == 0) {
      return false;
    }
    if (_remaining != null) _remaining = _remaining! - 1;
    _persist();
    notifyListeners();
    return true;
  }

  bool shouldLoseResponseAfterCommit(String operationKey) {
    if (_scenario != MockServerScenario.loseResponseAfterCommit ||
        !_lostResponseKeys.add(operationKey)) {
      return false;
    }
    return consume(MockServerScenario.loseResponseAfterCommit);
  }

  String faultLabel(MockServerScenario scenario) => switch (scenario) {
    MockServerScenario.succeed => 'Succeed',
    MockServerScenario.expireToken => '401 expired token; refresh succeeds',
    MockServerScenario.serverBusy => '503 server busy',
    MockServerScenario.rateLimit => '429 Retry-After: 1',
    MockServerScenario.timeout => 'Timeout before commit',
    MockServerScenario.loseResponseAfterCommit => 'Lose response after commit',
    MockServerScenario.staleContent => 'Stale content',
    MockServerScenario.malformedResponse => 'Malformed acknowledgement',
    MockServerScenario.invalidRequest => '400 invalid request',
    MockServerScenario.denyRefresh => 'Session expired',
    MockServerScenario.none => 'No fault',
  };

  void _persist() {
    final storage = _storage;
    if (storage == null) return;
    final write = _writeTail.then((_) async {
      await storage.write(
        _settingsKey,
        jsonEncode({
          'scenario': _scenario.name,
          'frequency': _frequency.name,
          'remaining': _remaining,
          'online': _online,
          'slow': _slow,
          'revision': _revision,
          'clockOffsetSeconds': _clockOffset.inSeconds,
        }),
      );
      await storage.write(_scenarioKey, _scenario.name);
    });
    _writeTail = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
  }
}

T? _enumByName<T extends Enum>(List<T> values, Object? name) =>
    values.where((value) => value.name == name).firstOrNull;

extension on MockServerScenario {
  String get label => switch (this) {
    MockServerScenario.succeed => 'Succeed',
    MockServerScenario.expireToken => '401 refresh',
    MockServerScenario.serverBusy => '503',
    MockServerScenario.rateLimit => '429',
    MockServerScenario.timeout => 'Timeout',
    MockServerScenario.loseResponseAfterCommit => 'Lost response',
    MockServerScenario.staleContent => 'Stale content',
    MockServerScenario.malformedResponse => 'Malformed ack',
    MockServerScenario.invalidRequest => '400',
    MockServerScenario.denyRefresh => 'Session expired',
    MockServerScenario.none => 'none',
  };
}
