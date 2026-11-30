import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:toga/core/errors.dart';
import 'package:toga/data/remote/lesson_codec.dart';
import 'package:toga/data/remote/submission_api.dart';
import 'package:toga/dev/mock/mock_auth_server.dart';
import 'package:toga/dev/mock/mock_lessons.dart';
import 'package:toga/dev/mock/mock_server_controls.dart';
import 'package:toga/dev/mock/mock_submissions.dart';
import 'package:toga/domain/submission.dart';

import '../support/auth_fakes.dart';

void main() {
  test('restores the selected scenario from mock controls storage', () async {
    final storage = InMemoryCredentialStorage();
    final original = MockServerControls(storage: storage);
    original.select(MockServerScenario.staleContent);
    await Future<void>.delayed(Duration.zero);

    final restored = MockServerControls(storage: storage);
    await restored.restore();

    expect(restored.scenario, MockServerScenario.staleContent);
  });

  test('applies a selected fault for its configured number of attempts', () {
    final controls = MockServerControls();
    controls.setFrequency(MockFaultFrequency.next2);
    controls.select(MockServerScenario.serverBusy);

    expect(controls.activeFaultSummary, 'Active: 503 x2 remaining');
    expect(controls.consume(MockServerScenario.serverBusy), isTrue);
    expect(controls.activeFaultSummary, 'Active: 503 x1 remaining');
    expect(controls.consume(MockServerScenario.serverBusy), isTrue);
    expect(controls.scenario, MockServerScenario.none);
    expect(controls.activeFaultSummary, 'Active: none');
  });

  late TestClock clock;
  late InMemoryCredentialStorage storage;
  late MockServerControls controls;
  late MockAuthServer auth;
  late MockLessonTransport lessons;
  late MockSubmissionTransport transport;
  late String token;
  late String learnerId;
  late Map<String, Object?> payload;
  const operationKey = 'demo-operation-key';

  setUp(() async {
    clock = TestClock();
    storage = InMemoryCredentialStorage();
    controls = MockServerControls();
    auth = MockAuthServer(clock, storage, offline: false, controls: controls);
    lessons = MockLessonTransport();
    learnerId = 'learner_a';
    final grant = await auth.post('/auth/session', {
      'fixtureAccount': learnerId,
    });
    token = grant['accessToken'] as String;
    final lesson = LessonCodec.decode(lessons.latestLesson('lesson-units'));
    payload = {
      'session_id': 'session-$learnerId',
      'lesson_id': lesson.id,
      'content_revision': lesson.revision,
      'answers': {
        for (final question in lesson.questions)
          question.id: '${question.correctOption}',
      },
    };
    transport = MockSubmissionTransport(
      auth,
      lessons,
      storage,
      offline: false,
      controls: controls,
    );
  });

  test(
    'expires one access token with a 401, then accepts the refreshed one',
    () async {
      controls.setFrequency(MockFaultFrequency.next1);
      controls.select(MockServerScenario.expireToken);
      await expectLater(
        transport.submit(token, payload, idempotencyKey: operationKey),
        throwsA(
          isA<AuthException>().having(
            (error) => error.reason,
            'reason',
            AuthFailureReason.sessionExpired,
          ),
        ),
      );

      final initialGrant = await auth.post('/auth/session', {
        'fixtureAccount': learnerId,
      });
      final refresh = await auth.post('/auth/refresh', {
        'refreshToken': initialGrant['refreshToken'],
      });
      final result = await transport.submit(
        refresh['accessToken'] as String,
        payload,
        idempotencyKey: operationKey,
      );
      expect((result as Map<String, Object?>)['status'], 'accepted');
    },
  );

  test('returns server busy and rate-limit failures', () async {
    controls.select(MockServerScenario.serverBusy);
    await expectLater(
      transport.submit(token, payload, idempotencyKey: operationKey),
      throwsA(
        isA<SubmissionFailure>().having((error) => error.status, 'status', 503),
      ),
    );

    controls.select(MockServerScenario.rateLimit);
    await expectLater(
      transport.submit(token, payload, idempotencyKey: operationKey),
      throwsA(
        isA<SubmissionFailure>()
            .having((error) => error.status, 'status', 429)
            .having(
              (error) => error.retryAfter,
              'retryAfter',
              const Duration(seconds: 1),
            ),
      ),
    );
  });

  test('times out and rejects stale content', () async {
    controls.select(MockServerScenario.timeout);
    await expectLater(
      transport.submit(token, payload, idempotencyKey: operationKey),
      throwsA(isA<TimeoutException>()),
    );

    controls.select(MockServerScenario.staleContent);
    await expectLater(
      transport.submit(token, payload, idempotencyKey: operationKey),
      throwsA(
        isA<SubmissionFailure>()
            .having((error) => error.status, 'status', 409)
            .having((error) => error.code, 'code', 'STALE_CONTENT'),
      ),
    );
  });

  test('commits once and loses the first acknowledgement', () async {
    controls.select(MockServerScenario.loseResponseAfterCommit);
    await expectLater(
      transport.submit(token, payload, idempotencyKey: operationKey),
      throwsA(isA<TimeoutException>()),
    );
    final replay = await transport.submit(
      token,
      payload,
      idempotencyKey: operationKey,
    );
    expect((replay as Map<String, Object?>)['submission_id'], isNotEmpty);
  });

  test(
    'reset server records removes replay receipts but keeps auth tickets',
    () async {
      await transport.submit(token, payload, idempotencyKey: operationKey);
      final receiptKey = 'toga.mock.receipt.$learnerId.$operationKey';
      expect(storage.values.containsKey(receiptKey), isTrue);

      await transport.resetServerRecords();

      expect(storage.values.containsKey(receiptKey), isFalse);
      expect(
        storage.values.containsKey('learner::$learnerId::mockServerTicket'),
        isTrue,
      );
    },
  );

  test(
    'returns malformed acknowledgement data for validation testing',
    () async {
      controls.select(MockServerScenario.malformedResponse);
      final result = await transport.submit(
        token,
        payload,
        idempotencyKey: operationKey,
      );
      expect(result, {'status': 'invalid acknowledgement'});
    },
  );

  test('SubmissionApi refuses the malformed acknowledgement', () async {
    controls.select(MockServerScenario.malformedResponse);
    final lesson = LessonCodec.decode(lessons.latestLesson('lesson-units'));
    final snapshot = SubmissionSnapshot(
      operationKey: operationKey,
      learnerId: learnerId,
      sessionId: 'session-$learnerId',
      lessonId: lesson.id,
      revision: lesson.revision,
      answers: {
        for (final question in lesson.questions)
          question.id: question.correctOption!,
      },
    );
    await expectLater(
      SubmissionApi(transport).submit(token, snapshot),
      throwsFormatException,
    );
  });

  test('denies the next mock refresh when that outcome is selected', () async {
    controls.select(MockServerScenario.denyRefresh);
    final grant = await auth.post('/auth/session', {
      'fixtureAccount': learnerId,
    });
    expect(
      controls.simulateExpiredToken(grant['accessToken'] as String),
      isTrue,
    );

    await expectLater(
      auth.post('/auth/refresh', {'refreshToken': grant['refreshToken']}),
      throwsA(isA<AuthException>()),
    );
  });
}
