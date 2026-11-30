import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:toga/data/local/outbox_store.dart';
import 'package:toga/data/remote/api_client.dart';
import 'package:toga/data/remote/submission_api.dart';
import 'package:toga/data/secure/token_store.dart';
import 'package:toga/domain/lesson.dart';
import 'package:toga/domain/submission.dart';
import 'package:toga/repositories/auth_repository.dart';
import 'package:toga/repositories/submission_repository.dart';

import '../support/auth_fakes.dart';

void main() {
  late TestClock clock;
  late OutboxStore store;
  late AuthRepository auth;

  final draft = LessonDraft(
    lesson: Lesson(
      id: 'lift',
      revision: 2,
      title: 'Lift',
      description: 'A lesson',
      questions: [
        for (var i = 0; i < 5; i++)
          QuizQuestion(
            id: 'q$i',
            prompt: 'Question $i',
            options: const [
              Option(id: '0', text: 'A'),
              Option(id: '1', text: 'B'),
            ],
          ),
      ],
    ),
    answers: {for (var i = 0; i < 5; i++) 'q$i': 0},
  );

  setUp(() async {
    clock = TestClock();
    final storage = InMemoryCredentialStorage();
    store = OutboxStore(storage);
    auth = AuthRepository(
      api: AuthApiClient(_VerifiedAuth(clock)),
      tokens: TokenStore(storage),
      clock: clock,
    );
    await auth.signInDemo('learner-a');
  });

  tearDown(() => auth.dispose());

  SubmissionRepository repository(_Transport transport) => SubmissionRepository(
    SubmissionApi(transport),
    store,
    auth,
    clock,
    delay: (duration) async => clock.time = clock.now().add(duration),
  );

  Map<String, Object?> ack(Map<String, Object?> payload, String key) => {
    'submission_id': 'server-receipt-$key',
    'session_id': payload['session_id'],
    'user_id': 'learner-a',
    'lesson_id': payload['lesson_id'],
    'content_revision': payload['content_revision'],
    'accepted_count': 5,
    'score': 5,
    'total': 5,
    'status': 'accepted',
  };

  test(
    'persists the snapshot before sending and replays a lost acknowledgement with the same key',
    () async {
      final attempted = <String>[];
      final repo = repository(
        _Transport((_, payload, key) async {
          final pending = (await store.read('learner-a'))['lift']!;
          expect(pending.pending, isTrue);
          expect(pending.delivery, SubmissionDelivery.uncertain);
          expect(pending.snapshot.operationKey, key);
          expect(payload['answers'], {
            for (final entry in pending.snapshot.answers.entries)
              entry.key: '${entry.value}',
          });
          attempted.add(key);
          if (attempted.length == 1) {
            throw TimeoutException('Response lost after commit');
          }
          return ack(payload, key);
        }),
      );

      final item = (await repo.enqueue('learner-a', draft, () => true))!;
      expect(item.status, SubmissionStatus.pending);
      expect(item.createdAt, clock.now());
      final changed = draft.copyWith(answers: {...draft.answers, 'q0': 1});
      expect(
        (await repo.enqueue(
          'learner-a',
          changed,
          () => true,
        ))?.snapshot.answers,
        draft.answers,
      );

      final result = await repo.sync(item, () => true);
      expect(
        result.ack?.receiptId,
        'server-receipt-${item.snapshot.operationKey}',
      );
      expect(result.status, SubmissionStatus.acknowledged);
      expect(result.attemptCount, 2);
      expect(attempted, [
        item.snapshot.operationKey,
        item.snapshot.operationKey,
      ]);
      expect(
        (await store.read('learner-a'))['lift']?.ack?.receiptId,
        'server-receipt-${item.snapshot.operationKey}',
      );
      await repo.sync(item, () => true);
      expect(attempted, hasLength(2));
    },
  );

  test(
    'does not acknowledge mismatched receipts or retry them in the same sync',
    () async {
      var requests = 0;
      final repo = repository(
        _Transport((_, payload, key) async {
          requests++;
          return {...ack(payload, key), 'user_id': 'learner-b'};
        }),
      );
      final item = (await repo.enqueue('learner-a', draft, () => true))!;
      final result = await repo.sync(item, () => true);
      expect(result.pending, isTrue);
      expect(result.status, SubmissionStatus.pending);
      expect(result.attemptCount, 1);
      expect(requests, 1);
      expect((await store.read('learner-a'))['lift']?.pending, isTrue);
    },
  );

  test(
    'limits transient failures to three requests and honors the retry budget',
    () async {
      var requests = 0;
      final repo = repository(
        _Transport((_, _, _) async {
          requests++;
          throw const SubmissionFailure(503);
        }),
      );
      final item = (await repo.enqueue('learner-a', draft, () => true))!;
      final result = await repo.sync(item, () => true);
      expect(result.pending, isTrue);
      expect(result.status, SubmissionStatus.pending);
      expect(result.attemptCount, 3);
      expect(requests, 3);

      requests = 0;
      final limited = repository(
        _Transport((_, _, _) async {
          requests++;
          throw const SubmissionFailure(429, retryAfter: Duration(seconds: 11));
        }),
      );
      await limited.sync(item, () => true);
      expect(requests, 1);
    },
  );

  test(
    'persists a stale revision as blocked and never replays it automatically',
    () async {
      var requests = 0;
      final repo = repository(
        _Transport((_, _, _) async {
          requests++;
          throw const SubmissionFailure(409, code: 'STALE_CONTENT');
        }),
      );
      final item = (await repo.enqueue('learner-a', draft, () => true))!;
      final blocked = await repo.sync(item, () => true);
      expect(blocked.rejection, SubmissionRejection.staleContent);
      expect(blocked.status, SubmissionStatus.stale);
      expect(
        (await store.read('learner-a'))['lift']?.rejection,
        SubmissionRejection.staleContent,
      );
      await repo.sync(item, () => true);
      expect(requests, 1);
    },
  );

  test('switching learners cannot send an old learner’s snapshot', () async {
    var requests = 0;
    final repo = repository(
      _Transport((_, payload, key) async {
        requests++;
        return ack(payload, key);
      }),
    );
    final item = (await repo.enqueue('learner-a', draft, () => true))!;
    await auth.signInDemo('learner-b');
    await repo.sync(item, () => true);
    expect(requests, 0);
    expect((await store.read('learner-a'))['lift']?.pending, isTrue);
    expect(await store.read('learner-b'), isEmpty);
  });

  test(
    'reconciles a persisted uncertain request after recreating the repository',
    () async {
      var attempts = 0;
      final first = repository(
        _Transport((_, _, _) async {
          if (++attempts == 1) throw TimeoutException('Response lost');
          throw const SubmissionFailure(503);
        }),
      );
      final item = (await first.enqueue('learner-a', draft, () => true))!;
      await first.sync(item, () => true);

      final restored = (await store.read('learner-a'))['lift']!;
      expect(restored.delivery, SubmissionDelivery.uncertain);
      final second = repository(
        _Transport((_, payload, key) async {
          expect(key, item.snapshot.operationKey);
          return ack(payload, key);
        }),
      );
      final progress = <SubmissionProgress>[];
      final result = await second.sync(
        restored,
        () => true,
        onProgress: (_, step) => progress.add(step),
      );
      expect(progress, [(attempt: 1, reconciling: true)]);
      expect(
        result.ack?.receiptId,
        'server-receipt-${item.snapshot.operationKey}',
      );
    },
  );
}

final class _Transport implements SubmissionTransport {
  _Transport(this.send);

  final Future<Object?> Function(String, Map<String, Object?>, String) send;

  @override
  Future<Object?> submit(
    String accessToken,
    Map<String, Object?> payload, {
    required String idempotencyKey,
  }) => send(accessToken, payload, idempotencyKey);
}

final class _VerifiedAuth implements AuthTransport {
  _VerifiedAuth(this.clock);
  final TestClock clock;

  @override
  Future<Map<String, Object?>> post(
    String path,
    Map<String, Object?> body,
  ) async => {
    'learnerId': body['fixtureAccount'],
    'learnerName': 'Fixture learner',
    'accessToken': 'fixture-access',
    'refreshToken': 'fixture-refresh',
    'privateAccessUntil': clock
        .now()
        .add(const Duration(hours: 24))
        .toIso8601String(),
  };
}
