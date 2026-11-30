import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:toga/core/errors.dart';
import 'package:toga/data/remote/api_client.dart';
import 'package:toga/data/secure/token_store.dart';
import 'package:toga/domain/learner.dart';
import 'package:toga/domain/session.dart';
import 'package:toga/repositories/auth_repository.dart';

import '../support/auth_fakes.dart';

const _expired = AuthException(AuthFailureReason.sessionExpired, 'Expired');
const _offline = AuthException(AuthFailureReason.networkUnavailable, 'Offline');

Matcher failsWith(AuthFailureReason reason) => throwsA(
  isA<AuthException>().having((error) => error.reason, 'reason', reason),
);

void main() {
  late TestClock clock;
  late InMemoryCredentialStorage storage;
  late TokenStore tokens;

  setUp(() {
    clock = TestClock();
    storage = InMemoryCredentialStorage();
    tokens = TokenStore(storage);
  });

  AuthRepository createRepository(AuthTransport transport) {
    final repository = AuthRepository(
      api: AuthApiClient(transport),
      tokens: tokens,
      clock: clock,
    );
    addTearDown(repository.dispose);
    return repository;
  }

  Map<String, Object?> grant(String learner, String access) => {
    'learnerId': learner,
    'learnerName': 'Name $learner',
    'accessToken': access,
    'refreshToken': 'refresh-$learner',
    'privateAccessUntil': clock
        .now()
        .add(const Duration(hours: 24))
        .toIso8601String(),
  };

  test('retries concurrent and late 401s with one shared refresh', () async {
    final refreshStarted = Completer<void>();
    final refreshResponse = Completer<Map<String, Object?>>();
    var refreshCount = 0;
    final repository = createRepository(
      _Transport((path, body) async {
        if (path == '/auth/login') return grant('a', 'old-access');
        expect(path, '/auth/refresh');
        expect(body['refreshToken'], 'refresh-a');
        refreshCount++;
        refreshStarted.complete();
        return refreshResponse.future;
      }),
    );
    await repository.signIn('a@example.com', 'example-credential');

    final saved =
        jsonDecode(storage.values.values.single) as Map<String, Object?>;
    expect(saved['refreshToken'], 'refresh-a');
    expect(saved.containsKey('accessToken'), isFalse);
    expect(saved.containsKey('password'), isFalse);

    final firstResponses = List.generate(3, (_) => Completer<String>());
    final attemptedTokens = List.generate(3, (_) => <String>[]);
    final requests = List.generate(3, (index) {
      return repository.withAuthentication((token) {
        attemptedTokens[index].add(token);
        return token == 'old-access'
            ? firstResponses[index].future
            : Future.value('completed');
      });
    });

    firstResponses[0].completeError(_expired);
    await refreshStarted.future;
    firstResponses[1].completeError(_expired);
    refreshResponse.complete(grant('a', 'new-access'));
    await Future.wait(requests.take(2));
    firstResponses[2].completeError(_expired);

    expect(await Future.wait(requests), everyElement('completed'));
    expect(attemptedTokens, everyElement(['old-access', 'new-access']));
    expect(refreshCount, 1);
  });

  test('a retried request never refreshes again', () async {
    var refreshCount = 0;
    var sent = 0;
    final repository = createRepository(
      _Transport((path, body) async {
        if (path == '/auth/refresh') refreshCount++;
        return grant('a', 'token-$refreshCount');
      }),
    );
    await repository.signIn('a@example.com', 'example-credential');

    await expectLater(
      repository.withAuthentication((_) async {
        sent++;
        throw _expired;
      }),
      failsWith(AuthFailureReason.sessionExpired),
    );
    expect(refreshCount, 1);
    expect(sent, 2);
  });

  test(
    'a denied refresh clears the client credentials and locks the UI',
    () async {
      final repository = createRepository(
        _Transport((path, body) async {
          if (path == '/auth/refresh') throw _expired;
          return grant('a', 'old-access');
        }),
      );
      final sessions = <Session?>[];
      final subscription = repository.sessionChanges.listen(sessions.add);
      addTearDown(subscription.cancel);
      await repository.signIn('a@example.com', 'example-credential');

      await expectLater(
        repository.withAuthentication((_) async => throw _expired),
        failsWith(AuthFailureReason.sessionExpired),
      );
      expect(sessions.map((session) => session?.learner.id), ['a', null]);
      expect(storage.values, isEmpty);
      await expectLater(
        repository.withAuthentication(
          (_) async => fail('A locked session sent a request'),
        ),
        failsWith(AuthFailureReason.sessionExpired),
      );
    },
  );

  test(
    'account switch rejects an old request and its in-flight refresh',
    () async {
      final refreshStarted = Completer<void>();
      final refreshResponse = Completer<Map<String, Object?>>();
      final repository = createRepository(
        _Transport((path, body) async {
          if (path == '/auth/refresh') {
            refreshStarted.complete();
            return refreshResponse.future;
          }
          final learner = body['fixtureAccount'] as String;
          return grant(learner, 'access-$learner');
        }),
      );
      await repository.signInDemo('a');
      final oldResponse = Completer<String>();
      final oldSuccess = repository.withAuthentication(
        (_) => oldResponse.future,
      );
      final oldRefresh = repository.withAuthentication(
        (_) async => throw _expired,
      );
      final oldSuccessCheck = expectLater(
        oldSuccess,
        failsWith(AuthFailureReason.staleSessionGeneration),
      );
      final oldRefreshCheck = expectLater(
        oldRefresh,
        failsWith(AuthFailureReason.staleSessionGeneration),
      );
      await refreshStarted.future;

      await repository.signOut();
      expect(await tokens.read(), isNull);
      await repository.signInDemo('b');
      oldResponse.complete('private result for A');
      refreshResponse.complete(grant('a', 'late-access-a'));
      await Future.wait([oldRefreshCheck, oldSuccessCheck]);

      expect((await tokens.read())?.session.learner.id, 'b');
      expect(
        await repository.withAuthentication((token) async => token),
        'access-b',
      );
    },
  );

  test('restore expires the original lease before trying to refresh', () async {
    var refreshRequests = 0;
    final repository = createRepository(
      _Transport((path, _) async {
        if (path == '/auth/refresh') refreshRequests++;
        return grant('a', 'access-a');
      }),
    );
    final expiry = clock.now().subtract(const Duration(seconds: 1));
    await tokens.write(
      StoredSession(
        session: Session(
          learner: const Learner(id: 'a', name: 'A'),
          privateAccessUntil: expiry,
        ),
        refreshToken: 'refresh-a',
      ),
    );

    await expectLater(
      repository.restore(),
      failsWith(AuthFailureReason.sessionExpired),
    );
    expect(refreshRequests, 0);
    expect(repository.expiredLearnerId, 'a');
    expect(await tokens.read(), isNull);
  });

  test(
    'offline restore respects the original lease and cannot send writes',
    () async {
      final repository = createRepository(
        _Transport((_, _) async => throw _offline),
      );
      final originalExpiry = clock.now().add(const Duration(hours: 24));
      await tokens.write(
        StoredSession(
          session: Session(
            learner: const Learner(id: 'a', name: 'A'),
            privateAccessUntil: originalExpiry,
          ),
          refreshToken: 'refresh-a',
        ),
      );
      final sessions = <Session?>[];
      final subscription = repository.sessionChanges.listen(sessions.add);
      addTearDown(subscription.cancel);
      clock.time = originalExpiry.subtract(const Duration(seconds: 1));

      await repository.restore();
      expect(sessions.single?.isOffline, isTrue);
      expect(sessions.single?.privateAccessUntil, originalExpiry);
      await expectLater(
        repository.withAuthentication(
          (_) async => fail('An offline session sent a request'),
        ),
        failsWith(AuthFailureReason.networkUnavailable),
      );
      expect(sessions, hasLength(1));

      clock.time = originalExpiry;
      repository.lockIfLeaseExpired();
      expect(sessions.last, isNull);
      await expectLater(
        repository.restore(),
        failsWith(AuthFailureReason.sessionExpired),
      );
      expect(sessions, hasLength(2));
      expect(await tokens.read(), isNull);
    },
  );

  test('rejects a grant that names a different demo account', () async {
    final repository = createRepository(
      _Transport((_, _) async => grant('b', 'access-b')),
    );

    await expectLater(
      repository.signInDemo('a'),
      failsWith(AuthFailureReason.invalidResponse),
    );
    expect(await tokens.read(), isNull);
  });

  test(
    'reports a corrupt secure session without revealing its contents',
    () async {
      const invalidRecord = 'unparseable-private-value';
      await tokens.write(
        StoredSession(
          session: Session(
            learner: const Learner(id: 'a', name: 'A'),
            privateAccessUntil: clock.now(),
          ),
          refreshToken: 'refresh-a',
        ),
      );
      storage.values.updateAll((_, _) => invalidRecord);
      final repository = createRepository(
        _Transport((_, _) async => fail('Unexpected HTTP call')),
      );

      await expectLater(
        repository.restore(),
        throwsA(
          isA<AuthException>()
              .having(
                (error) => error.reason,
                'reason',
                AuthFailureReason.secureStorageUnavailable,
              )
              .having(
                (error) => error.message,
                'message',
                isNot(contains(invalidRecord)),
              ),
        ),
      );
    },
  );
}

final class _Transport implements AuthTransport {
  _Transport(this.request);

  final Future<Map<String, Object?>> Function(String, Map<String, Object?>)
  request;

  @override
  Future<Map<String, Object?>> post(String path, Map<String, Object?> body) =>
      request(path, body);
}
