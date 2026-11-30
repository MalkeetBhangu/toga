import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../core/clock.dart';
import '../core/errors.dart';
import '../data/local/outbox_store.dart';
import '../data/remote/submission_api.dart';
import '../domain/lesson.dart';
import '../domain/submission.dart';
import '../sync/retry_policy.dart';
import 'auth_repository.dart';

final class SubmissionRepository {
  SubmissionRepository(
    this._api,
    this._store,
    this._auth,
    this._clock, {
    Future<void> Function(Duration)? delay,
  }) : _delay = delay ?? Future<void>.delayed;

  final SubmissionApi _api;
  final OutboxStore _store;
  final AuthRepository _auth;
  final Clock _clock;
  final Future<void> Function(Duration) _delay;
  Future<void> _tail = Future<void>.value();
  bool _syncing = false;

  Future<Map<String, OutboxItem>> load(String learnerId) =>
      _serialize(() => _store.read(learnerId));

  Future<void> clear(String learnerId) =>
      _serialize(() => _store.clear(learnerId));

  Future<void> discardStale(String learnerId, String lessonId) =>
      _serialize(() async {
        final entries = await _store.read(learnerId);
        if (entries[lessonId]?.rejection != SubmissionRejection.staleContent) {
          return;
        }
        entries.remove(lessonId);
        await _store.write(learnerId, entries);
      });

  Future<OutboxItem?> enqueue(
    String learnerId,
    LessonDraft draft,
    bool Function() current, {
    String? sessionId,
  }) => _serialize(() async {
    if (!current()) return null;
    final items = await _store.read(learnerId);
    if (!current()) return null;
    final existing = items[draft.lesson.id];
    if (existing != null) return existing;
    if (draft.answers.length != draft.lesson.questions.length) return null;
    final answers = <String, int>{};
    for (final question in draft.lesson.questions) {
      final answer = draft.answers[question.id];
      if (answer == null || answer < 0 || answer >= question.options.length) {
        return null;
      }
      answers[question.id] = answer;
    }
    final random = Random.secure();
    final item = OutboxItem(
      snapshot: SubmissionSnapshot(
        operationKey: base64UrlEncode(
          List.generate(24, (_) => random.nextInt(256)),
        ),
        learnerId: learnerId,
        sessionId: sessionId ?? 'session-$learnerId',
        lessonId: draft.lesson.id,
        revision: draft.lesson.revision,
        answers: answers,
      ),
      status: SubmissionStatus.pending,
      createdAt: _clock.now(),
      updatedAt: _clock.now(),
    );
    items[draft.lesson.id] = item;
    await _store.write(learnerId, items);
    return current() ? item : null;
  });

  Future<OutboxItem> sync(
    OutboxItem item,
    bool Function() current, {
    void Function(OutboxItem item, SubmissionProgress progress)? onProgress,
  }) async {
    if (_syncing || !item.pending || !current()) return item;
    _syncing = true;
    final deadline = _clock.now().add(SubmissionRetryPolicy.budget);
    try {
      final snapshot = item.snapshot;
      final stored = (await load(snapshot.learnerId))[snapshot.lessonId];
      if (!current() ||
          stored == null ||
          stored.snapshot.operationKey != snapshot.operationKey) {
        return item;
      }
      return stored.pending
          ? await _send(stored, current, deadline, onProgress)
          : stored;
    } finally {
      _syncing = false;
    }
  }

  Future<OutboxItem> _send(
    OutboxItem item,
    bool Function() current,
    DateTime deadline,
    void Function(OutboxItem item, SubmissionProgress progress)? onProgress,
  ) async {
    final snapshot = item.snapshot;
    var tracked = item;
    var sent = 0;
    Duration remaining() => deadline.difference(_clock.now());

    for (
      var attempt = 1;
      attempt <= SubmissionRetryPolicy.attempts;
      attempt++
    ) {
      if (!current() ||
          remaining() <= Duration.zero ||
          sent >= SubmissionRetryPolicy.attempts) {
        break;
      }
      var liveAttempt = true;
      Duration? retryAfter;
      final reconciling = tracked.delivery == SubmissionDelivery.uncertain;
      final prior = tracked;
      final previousAttempts = sent;
      bool canSend() =>
          liveAttempt &&
          current() &&
          remaining() > Duration.zero &&
          sent < SubmissionRetryPolicy.attempts;
      try {
        tracked = await _record(
          tracked.copyWith(
            delivery: SubmissionDelivery.uncertain,
            status: SubmissionStatus.syncing,
            attemptCount: tracked.attemptCount + 1,
            clearLastErrorCode: true,
            updatedAt: _clock.now(),
          ),
          tracked,
          current,
        );
        if (!canSend() || tracked.delivery != SubmissionDelivery.uncertain) {
          break;
        }
        final timeout = remaining() < SubmissionRetryPolicy.timeout
            ? remaining()
            : SubmissionRetryPolicy.timeout;
        final ack = await _auth
            .withAuthentication((token) {
              if (!canSend()) {
                throw TimeoutException('Submission attempt closed.');
              }
              sent++;
              onProgress?.call(tracked, (
                attempt: sent,
                reconciling: reconciling,
              ));
              return _api.submit(token, snapshot);
            }, expectedLearnerId: snapshot.learnerId)
            .timeout(timeout);
        return _record(
          tracked.copyWith(
            ack: ack,
            status: SubmissionStatus.acknowledged,
            clearLastErrorCode: true,
            updatedAt: _clock.now(),
          ),
          tracked,
          current,
        );
      } on SubmissionFailure catch (error) {
        final rejection = switch (error.status) {
          409 when error.code == 'STALE_CONTENT' =>
            SubmissionRejection.staleContent,
          400 || 422 => SubmissionRejection.invalidAnswers,
          403 => SubmissionRejection.permissionDenied,
          _ => null,
        };
        if (rejection != null) {
          return _record(
            tracked.copyWith(
              rejection: rejection,
              status: rejection == SubmissionRejection.staleContent
                  ? SubmissionStatus.stale
                  : SubmissionStatus.failed,
              lastErrorCode: error.code ?? 'http_${error.status}',
              updatedAt: _clock.now(),
            ),
            tracked,
            current,
          );
        }
        if (error.status != 429 && error.status != 503) return tracked;
        tracked = await _record(
          tracked.copyWith(
            delivery: reconciling ? tracked.delivery : SubmissionDelivery.busy,
            status: SubmissionStatus.pending,
            lastErrorCode: 'http_${error.status}',
            updatedAt: _clock.now(),
          ),
          tracked,
          current,
        );
        retryAfter = error.retryAfter;
      } on TimeoutException {
        // A retry uses the same persisted snapshot and operation key.
        tracked = await _record(
          tracked.copyWith(
            status: SubmissionStatus.pending,
            lastErrorCode: 'timeout',
            updatedAt: _clock.now(),
          ),
          tracked,
          current,
        );
      } on AuthException {
        if (sent == previousAttempts && !reconciling) {
          return _record(prior, tracked, current);
        }
        return _record(
          tracked.copyWith(
            status: SubmissionStatus.authRequired,
            lastErrorCode: 'auth_required',
            updatedAt: _clock.now(),
          ),
          tracked,
          current,
        );
      } on FormatException {
        // An invalid acknowledgement cannot move this item out of the queue.
        return _record(
          tracked.copyWith(
            status: SubmissionStatus.pending,
            lastErrorCode: 'malformed_ack',
            updatedAt: _clock.now(),
          ),
          tracked,
          current,
        );
      } finally {
        liveAttempt = false;
      }
      final delay = retryAfter ?? SubmissionRetryPolicy.delay(attempt);
      if (!current() ||
          attempt == SubmissionRetryPolicy.attempts ||
          sent >= SubmissionRetryPolicy.attempts ||
          delay >= remaining()) {
        break;
      }
      await _delay(delay.isNegative ? Duration.zero : delay);
    }
    if (tracked.status == SubmissionStatus.syncing) {
      return _record(
        tracked.copyWith(
          status: SubmissionStatus.pending,
          updatedAt: _clock.now(),
        ),
        tracked,
        current,
      );
    }
    return tracked;
  }

  Future<OutboxItem> _record(
    OutboxItem updated,
    OutboxItem original,
    bool Function() current,
  ) => _serialize(() async {
    if (!current()) return original;
    final snapshot = updated.snapshot;
    final items = await _store.read(snapshot.learnerId);
    final stored = items[snapshot.lessonId];
    if (!current() ||
        stored?.pending != true ||
        stored!.snapshot.operationKey != snapshot.operationKey) {
      return original;
    }
    items[snapshot.lessonId] = updated;
    await _store.write(snapshot.learnerId, items);
    return current() ? updated : original;
  });

  Future<T> _serialize<T>(Future<T> Function() action) {
    final task = _tail.then((_) => action());
    _tail = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }
}
