import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toga/data/remote/submission_api.dart';
import 'package:toga/main.dart' as app;

import '../support/auth_fakes.dart';

void main() {
  const lesson = 'Aviation study units';
  const choices = [
    '60',
    'Length',
    'Volume',
    'Speed',
    'Coordinated Universal Time',
  ];

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.enterText(
      find.byType(TextFormField).first,
      'learner-a@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'toga-demo-123');
    await tap(tester, 'Sign in');
    await tap(tester, 'Continue');
  }

  Future<void> start(
    WidgetTester tester, {
    bool alreadySignedIn = false,
  }) async {
    if (!alreadySignedIn) await signIn(tester);
    await tap(tester, lesson);
    await tap(tester, 'Start quiz');
  }

  Future<void> answerAndReview(
    WidgetTester tester, {
    bool skipLast = false,
  }) async {
    for (var index = 0; index < choices.length; index++) {
      final last = index == choices.length - 1;
      if (!last || !skipLast) await tap(tester, choices[index]);
      await tap(tester, last ? 'Review' : 'Next');
    }
  }

  testWidgets('expired session reports a saved pending submission', (
    tester,
  ) async {
    final client = InMemoryCredentialStorage();
    final server = InMemoryCredentialStorage();
    final clock = TestClock();
    Widget build({bool offline = false}) => app.createMockApp(
      clientStorage: client,
      serverStorage: server,
      clock: clock,
      offline: offline,
    );

    await tester.pumpWidget(build());
    await tester.pumpAndSettle();
    await signIn(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(build(offline: true));
    await tester.pumpAndSettle();
    await start(tester, alreadySignedIn: true);
    await answerAndReview(tester);
    await tap(tester, 'Submit');
    expect(
      find.text('Saved safely. Will send when a connection is available'),
      findsOneWidget,
    );
    final queueKey = client.values.keys.singleWhere(
      (key) => key.contains('.outbox.'),
    );
    final queued = client.values[queueKey];

    clock.time = clock.time.add(const Duration(hours: 24));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(build(offline: true));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Session expired'), findsNothing);
    final downloads = find.text('View downloaded lessons');
    await tester.ensureVisible(downloads);
    await tester.tap(downloads);
    await tester.pumpAndSettle();
    await tap(tester, lesson);
    await tap(tester, 'Start quiz');
    expect(find.text('Session expired'), findsOneWidget);
    expect(
      find.text(
        'Submission pending: saved answers still need server confirmation. Sign in again to sync them.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Private lesson progress is hidden while locked'),
      findsOneWidget,
    );
    expect(client.values[queueKey], queued);
  });

  testWidgets(
    'reviews every answer, jumps to an edit and shows a confirmed submission',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 884));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        app.createMockApp(
          clientStorage: InMemoryCredentialStorage(),
          serverStorage: InMemoryCredentialStorage(),
          clock: TestClock(),
        ),
      );
      await tester.pumpAndSettle();
      await start(tester);
      await answerAndReview(tester, skipLast: true);
      expect(find.text('Review'), findsOneWidget);
      expect(find.text('Unsynced answers'), findsOneWidget);
      expect(find.text('Unanswered'), findsOneWidget);
      expect(find.text('Edit'), findsNWidgets(5));
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Submit'))
            .onPressed,
        isNull,
      );

      await tester.tap(find.text('Edit').last);
      await tester.pumpAndSettle();
      expect(find.text('Question 5 of 5'), findsOneWidget);
      await tap(tester, choices.last);
      await tap(tester, 'Back to review');
      expect(find.text(choices.last), findsOneWidget);
      expect(find.text('Unanswered'), findsNothing);

      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();
      expect(find.text('Question 1 of 5'), findsOneWidget);
      const updated = '30';
      await tap(tester, updated);
      await tap(tester, 'Back to review');
      expect(find.text(updated), findsOneWidget);
      expect(find.text(choices.first), findsNothing);

      await tap(tester, 'Submit');
      expect(find.text('Server received your submission'), findsOneWidget);
      expect(find.text('Acknowledged'), findsOneWidget);
      expect(find.text('Server score: 4 / 5'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      await tap(tester, 'Back to lessons');
      expect(find.text('Submitted'), findsOneWidget);
    },
  );

  testWidgets('queues offline across restart and confirms when online', (
    tester,
  ) async {
    final client = InMemoryCredentialStorage();
    final server = InMemoryCredentialStorage();
    final clock = TestClock();
    Widget build({bool offline = false}) => app.createMockApp(
      clientStorage: client,
      serverStorage: server,
      clock: clock,
      offline: offline,
    );
    Future<void> mount({required bool offline}) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(build(offline: offline));
      await tester.pumpAndSettle();
    }

    await mount(offline: false);
    await signIn(tester);
    await mount(offline: true);
    await start(tester, alreadySignedIn: true);
    await answerAndReview(tester);
    await tap(tester, 'Submit');
    expect(
      find.text('Saved safely. Will send when a connection is available'),
      findsOneWidget,
    );
    expect(find.text('Submitted'), findsNothing);
    final queueKey = client.values.keys.singleWhere(
      (key) => key.contains('.outbox.'),
    );
    final queued = client.values[queueKey];

    await mount(offline: true);
    await tap(tester, lesson);
    await tap(tester, 'View submission');
    expect(find.text('Pending submission'), findsOneWidget);
    expect(find.text('Submitted answers are locked'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(client.values[queueKey], queued);

    await mount(offline: false);
    await tap(tester, lesson);
    await tap(tester, 'View submission');
    expect(find.text('Server received your submission'), findsOneWidget);
  });

  testWidgets(
    'shows real attempts, a retryable failure and reconciliation with locked answers',
    (tester) async {
      final transport = _HeldSubmissions();
      await tester.pumpWidget(
        app.createMockApp(
          clientStorage: InMemoryCredentialStorage(),
          serverStorage: InMemoryCredentialStorage(),
          clock: TestClock(),
          submissionTransport: transport,
        ),
      );
      await tester.pumpAndSettle();
      await start(tester);
      await answerAndReview(tester);

      Future<void> waitForRequest(int count) async {
        for (var i = 0; i < 8 && transport.payloads.length < count; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pump();
        expect(transport.payloads, hasLength(count));
      }

      await tester.tap(find.text('Submit'));
      for (var attempt = 1; attempt <= 3; attempt++) {
        await waitForRequest(attempt);
        expect(find.text('Sending - attempt $attempt of 3'), findsOneWidget);
        expect(find.text('Submitted answers are locked'), findsOneWidget);
        expect(find.text('Edit'), findsNothing);
        transport.responses.last.completeError(
          const SubmissionFailure(503, retryAfter: Duration.zero),
        );
      }
      await tester.pumpAndSettle();
      expect(find.text('Failed'), findsOneWidget);
      expect(find.text('Server busy, try again'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await waitForRequest(4);
      expect(find.text('Sending - attempt 1 of 3'), findsOneWidget);
      transport.responses.last.completeError(TimeoutException('Lost response'));
      await waitForRequest(5);
      expect(
        find.text('Checking whether your earlier submission was received…'),
        findsOneWidget,
      );
      expect(find.text('Submitted answers are locked'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(transport.idempotencyKeys.toSet(), hasLength(1));
      expect(transport.payloads.last.containsKey('localScore'), isFalse);

      transport.responses.last.complete({
        'submission_id': 'fixture-receipt',
        'session_id': transport.payloads.last['session_id'],
        'user_id': 'learner_a',
        'lesson_id': transport.payloads.last['lesson_id'],
        'content_revision': transport.payloads.last['content_revision'],
        'accepted_count': 5,
        'score': 5,
        'total': 5,
        'status': 'accepted',
      });
      await tester.pumpAndSettle();
      expect(find.text('Acknowledged'), findsOneWidget);
      expect(find.text('Server score: 5 / 5'), findsOneWidget);
    },
  );
}

final class _HeldSubmissions implements SubmissionTransport {
  final payloads = <Map<String, Object?>>[];
  final idempotencyKeys = <String>[];
  final responses = <Completer<Object?>>[];

  @override
  Future<Object?> submit(
    String accessToken,
    Map<String, Object?> payload, {
    required String idempotencyKey,
  }) {
    payloads.add(payload);
    idempotencyKeys.add(idempotencyKey);
    final response = Completer<Object?>();
    responses.add(response);
    return response.future;
  }
}
