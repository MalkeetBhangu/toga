import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toga/main.dart' as app;

import '../support/auth_fakes.dart';

void main() {
  const lift = 'Aviation study units';
  const navigation = 'Practice with units';
  final chooseDemo = find.text('Choose a demo learner');
  final continueButton = find.text('Continue');

  Future<void> signIn(WidgetTester tester) async {
    await tester.tap(chooseDemo);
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
      await tester.pumpWidget(
        app.createMockApp(
          clock: TestClock(),
          clientStorage: InMemoryCredentialStorage(),
          serverStorage: InMemoryCredentialStorage(),
        ),
      );
      await tester.pumpAndSettle();
      await signIn(tester);

      await tester.tap(find.text('Offline cached'));
      await tester.pumpAndSettle();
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

  testWidgets(
    'shows two lessons and distinguishes empty, failed and cached feeds',
    (tester) async {
      await tester.pumpWidget(
        app.createMockApp(
          clock: TestClock(),
          clientStorage: InMemoryCredentialStorage(),
          serverStorage: InMemoryCredentialStorage(),
        ),
      );
      await tester.pumpAndSettle();
      await signIn(tester);
      expect(find.text(lift), findsOneWidget);
      expect(find.text(navigation), findsOneWidget);

      await tester.tap(find.text('Empty'));
      await tester.pumpAndSettle();
      expect(find.text('No lessons are available.'), findsOneWidget);
      expect(find.text(lift), findsNothing);

      await tester.tap(find.text('Error'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Lessons could not be refreshed. Showing downloaded content.',
        ),
        findsOneWidget,
      );
      expect(find.text(lift), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Offline cached'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Offline — showing downloaded content.'),
        findsOneWidget,
      );
      expect(find.textContaining('24h 00m'), findsOneWidget);
      expect(find.text('Cached'), findsNWidgets(2));
    },
  );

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
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.text('Start quiz'), findsNothing);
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
      expect(find.textContaining('Any unsynced work'), findsOneWidget);
      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();
      expect(
        study.values.keys.any((key) => key.endsWith('.learner_a')),
        isFalse,
      );

      await tester.tap(find.text('Learner B'));
      await tester.pumpAndSettle();
      await tester.tap(continueButton);
      await tester.pumpAndSettle();
      expect(find.text('Learner B'), findsOneWidget);
      expect(find.text('1 of 5 answered'), findsNothing);
      expect(find.text('Not started'), findsNWidgets(2));
    },
  );
}
