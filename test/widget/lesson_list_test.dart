import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toga/dev/mock/mock_server_controls.dart';
import 'package:toga/dev/mock/mock_server_controls_sheet.dart';
import 'package:toga/main.dart' as app;

import '../support/auth_fakes.dart';

void main() {
  const lift = 'Aviation study units';
  const navigation = 'Practice with units';
  final continueButton = find.text('Continue');

  Future<void> signIn(WidgetTester tester) async {
    final email = find.byType(TextFormField).first;
    final password = find.byType(TextFormField).last;
    await tester.enterText(email, 'learner-a@example.com');
    await tester.enterText(password, 'toga-demo-123');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
  }

  Future<void> answerFirstQuestion(WidgetTester tester) async {
    await tester.tap(find.text(lift));
    await tester.pumpAndSettle();
    expect(find.text('Lesson detail'), findsOneWidget);
    expect(find.text('Revision 1'), findsOneWidget);
    expect(
      find.textContaining('Synthetic TOGA hiring exercise content.'),
      findsOneWidget,
    );
    expect(find.text('Question 1 of 5'), findsNothing);
    await tester.tap(find.text('Start quiz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('60'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Question 2 of 5'), findsOneWidget);
  }

  testWidgets(
    'quiz shows the saved selection and a dismissible restore notice',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 884));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final client = InMemoryCredentialStorage();
      final server = InMemoryCredentialStorage();
      final clock = TestClock();
      Widget build({bool offline = false}) => app.createMockApp(
        clock: clock,
        clientStorage: client,
        serverStorage: server,
        offline: offline,
      );

      await tester.pumpWidget(build());
      await tester.pumpAndSettle();
      await signIn(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(build(offline: true));
      await tester.pumpAndSettle();
      expect(find.textContaining('24h 00m 00s'), findsOneWidget);
      clock.time = clock.time.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('23h 59m 59s'), findsOneWidget);

      await tester.tap(find.text(lift));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start quiz'));
      await tester.pumpAndSettle();
      expect(find.text('Offline mode'), findsOneWidget);
      expect(find.text('Saved on this device'), findsNothing);
      expect(find.text('Dismiss'), findsNothing);

      final previous = find.widgetWithText(OutlinedButton, 'Previous');
      final next = find.widgetWithText(FilledButton, 'Next');
      expect(tester.widget<OutlinedButton>(previous).onPressed, isNull);
      expect(tester.getRect(previous).width, tester.getRect(next).width);
      expect(
        tester.getRect(find.text('Offline mode')).right,
        closeTo(tester.getRect(next).right, 0.01),
      );
      for (var question = 0; question < 3; question++) {
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Speed'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text('Saved on this device'), findsOneWidget);

      await tester.tap(find.byTooltip('Close quiz'));
      await tester.pumpAndSettle();
      expect(find.text('Lesson detail'), findsOneWidget);
      await tester.tap(find.text('Resume quiz'));
      await tester.pumpAndSettle();
      const restored = 'Restored your progress (Revision 1)\n— Question 4 of 5';
      expect(find.text(restored), findsOneWidget);
      expect(find.text('Question 4 of 5'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text(restored), findsNothing);
      expect(find.text('Question 4 of 5'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      await tester.tap(previous);
      await tester.pumpAndSettle();
      expect(find.text('Question 3 of 5'), findsOneWidget);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text(restored), findsNothing);
    },
  );

  testWidgets('mock server controls open and select a failure scenario', (
    tester,
  ) async {
    final controls = MockServerControls();
    await tester.pumpWidget(
      app.createMockApp(
        clock: TestClock(),
        clientStorage: InMemoryCredentialStorage(),
        serverStorage: InMemoryCredentialStorage(),
        mockServerControls: controls,
      ),
    );
    await tester.pumpAndSettle();
    await signIn(tester);
    expect(find.text(lift), findsOneWidget);
    expect(find.text(navigation), findsOneWidget);
    expect(find.text('Offline cached'), findsNothing);
    expect(find.text('Online'), findsNothing);
    expect(find.text('Empty'), findsNothing);
    expect(find.text('Error'), findsNothing);

    await tester.tap(find.byTooltip('Mock server controls'));
    await tester.pumpAndSettle();
    expect(find.text('DEV ONLY'), findsOneWidget);
    expect(find.text('Mock server controls'), findsOneWidget);
    Future<void> reveal(String label) async {
      await tester.scrollUntilVisible(
        find.text(label),
        100,
        scrollable: find.descendant(
          of: find.byType(MockServerControlsSheet),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text(label), findsOneWidget);
    }

    for (final label in [
      'Network',
      'Speed',
      'Server revision',
      'Next submit outcome',
      'Expire token (401, refresh succeeds)',
      'Server busy (503)',
      'Rate limit (429 with Retry-After)',
      'Timeout',
      'Lose response after commit',
      'Malformed response',
      'Invalid request (400)',
      'Expire session now (refresh denied)',
      'Stale content',
      'Clock',
      '+1 hour',
      '+25 hours',
      'Reset clock',
      'Reset server records',
      'Clear local cache',
    ]) {
      await reveal(label);
    }

    final sheetScrollable = find.descendant(
      of: find.byType(MockServerControlsSheet),
      matching: find.byType(Scrollable),
    );
    await tester.drag(sheetScrollable, const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Server busy (503)'));
    await tester.tap(find.text('Server busy (503)'));
    expect(controls.scenario, MockServerScenario.serverBusy);
    await tester.pump();
    await tester.tap(find.text('Server busy (503)'));
    expect(controls.scenario, MockServerScenario.none);
    await tester.tap(find.byTooltip('Close mock server controls'));
    await tester.pumpAndSettle();
  });

  testWidgets('updated lesson prompts to review or reset the saved draft', (
    tester,
  ) async {
    final client = InMemoryCredentialStorage();
    final server = InMemoryCredentialStorage();
    final controls = MockServerControls();
    Widget build({required int revision}) => app.createMockApp(
      clientStorage: client,
      serverStorage: server,
      clock: TestClock(),
      unitsRevision: revision,
      mockServerControls: controls,
    );

    await tester.pumpWidget(build(revision: 1));
    await tester.pumpAndSettle();
    await signIn(tester);
    await tester.tap(find.text(lift));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start quiz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('60'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close quiz'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mock server controls'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Stale content'),
      100,
      scrollable: find.descendant(
        of: find.byType(MockServerControlsSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('Stale content'));
    await tester.pumpAndSettle();
    expect(controls.scenario, MockServerScenario.staleContent);
    await tester.tap(find.byTooltip('Close mock server controls'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aviation study units revised'));
    await tester.pumpAndSettle();

    expect(find.text('Lesson updated'), findsOneWidget);
    expect(find.text('Automatic sending paused'), findsOneWidget);
    expect(
      find.text(
        'A new version of this quiz is available. Your answers are kept safe.',
      ),
      findsOneWidget,
    );
    expect(find.text('Review my answers'), findsOneWidget);
    expect(find.text('Start new version (reset draft)'), findsOneWidget);

    await tester.tap(find.text('Start new version (reset draft)'));
    await tester.pumpAndSettle();
    expect(find.text('Lesson updated'), findsNothing);
    await tester.tap(find.text('Resume quiz'));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 5'), findsOneWidget);
    expect(
      find.text('Restored your progress (Revision 2)\n— Question 1 of 5'),
      findsOneWidget,
    );
  });

  testWidgets(
    'offline relaunch restores answer and position then hides progress when the lease expires',
    (tester) async {
      final client = InMemoryCredentialStorage();
      final server = InMemoryCredentialStorage();
      final study = InMemoryCredentialStorage();
      final clock = TestClock();
      Widget build({bool offline = false}) => app.createMockApp(
        clientStorage: client,
        serverStorage: server,
        studyStorage: study,
        clock: clock,
        offline: offline,
      );
      Future<void> relaunchOffline() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(build(offline: true));
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(build());
      await tester.pumpAndSettle();
      await signIn(tester);
      await answerFirstQuestion(tester);
      await relaunchOffline();
      expect(find.text('1 of 5 answered'), findsOneWidget);
      expect(find.text('Unsynced answers'), findsOneWidget);

      await tester.tap(find.text(lift));
      await tester.pumpAndSettle();
      expect(find.text('Lesson detail'), findsOneWidget);
      expect(find.text('Question 2 of 5'), findsNothing);
      await tester.tap(find.text('Resume quiz'));
      await tester.pumpAndSettle();
      expect(find.text('Question 2 of 5'), findsOneWidget);

      clock.time = clock.time.add(const Duration(hours: 24));
      await relaunchOffline();
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Session expired'), findsNothing);
      final downloads = find.text('View downloaded lessons');
      await tester.ensureVisible(downloads);
      await tester.tap(downloads);
      await tester.pumpAndSettle();
      expect(find.text(lift), findsOneWidget);
      expect(find.text('1 of 5 answered'), findsNothing);
      await tester.tap(find.text(lift));
      await tester.pumpAndSettle();
      expect(
        find.text('Read-only lesson. Sign in to save answers.'),
        findsOneWidget,
      );
      expect(find.text('Start quiz'), findsOneWidget);
      await tester.tap(find.text('Start quiz'));
      await tester.pumpAndSettle();
      expect(find.text('Session expired'), findsOneWidget);
      expect(
        find.text('Private lesson progress is hidden while locked'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'confirmed switching deletes the previous learner draft and hides progress',
    (tester) async {
      final study = InMemoryCredentialStorage();
      await tester.pumpWidget(
        app.createMockApp(
          clock: TestClock(),
          clientStorage: InMemoryCredentialStorage(),
          serverStorage: InMemoryCredentialStorage(),
          studyStorage: study,
        ),
      );
      await tester.pumpAndSettle();
      await signIn(tester);
      await answerFirstQuestion(tester);
      await tester.tap(find.byTooltip('Close quiz'));
      await tester.pumpAndSettle();
      expect(find.text('Resume quiz'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 5 answered'), findsOneWidget);
      expect(
        study.values.keys.any((key) => key.endsWith('.learner_a')),
        isTrue,
      );

      await tester.tap(find.byTooltip('Learner menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Switch learner'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'You have 1 unsynced answer. Switching learner will remove this learner’s data from this device.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Sync first'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Draft answers must be submitted from the quiz before they can be synced.',
        ),
        findsOneWidget,
      );
      expect(find.text('Unsynced answers'), findsNWidgets(2));
      await tester.tap(find.text('Switch anyway'));
      await tester.pumpAndSettle();
      expect(
        study.values.keys.any((key) => key.endsWith('.learner_a')),
        isFalse,
      );

      await tester.enterText(
        find.byType(TextFormField).first,
        'learner-b@example.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'toga-demo-123');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      await tester.tap(continueButton);
      await tester.pumpAndSettle();
      expect(find.text('Learner B'), findsOneWidget);
      expect(find.text('1 of 5 answered'), findsNothing);
      expect(find.text('Not started'), findsNWidgets(2));
    },
  );
}
