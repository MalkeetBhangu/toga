import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toga/main.dart' as app;

import '../support/auth_fakes.dart';

void main() {
  final email = find.byType(TextFormField).first;
  final password = find.byType(TextFormField).last;
  final signIn = find.widgetWithText(FilledButton, 'Sign in');
  final chooseDemo = find.widgetWithText(
    OutlinedButton,
    'Choose a demo learner',
  );
  final continueButton = find.widgetWithText(FilledButton, 'Continue');
  final learnerA = find.byKey(const ValueKey('learner_a'));
  final learnerB = find.byKey(const ValueKey('learner_b'));

  Future<void> mountMock(WidgetTester tester) async {
    await tester.pumpWidget(
      app.createMockApp(
        clientStorage: InMemoryCredentialStorage(),
        serverStorage: InMemoryCredentialStorage(),
        clock: TestClock(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('fixture builds guide email sign-in to the learner selector', (
    tester,
  ) async {
    await mountMock(tester);

    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(continueButton, findsNothing);
    expect(find.text('Enter your email address.'), findsOneWidget);

    await tester.enterText(email, 'learner-b@example.com');
    await tester.enterText(password, 'wrong-test-password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      find.text('Choose a demo learner to sign in to this fixture build.'),
      findsOneWidget,
    );
    expect(find.text('Lessons'), findsNothing);

    await tester.ensureVisible(chooseDemo);
    await tester.pumpAndSettle();
    await tester.tap(chooseDemo);
    await tester.pumpAndSettle();
    final selected = find.byIcon(Icons.radio_button_checked);
    expect(find.descendant(of: learnerA, matching: selected), findsOneWidget);
    await tester.tap(learnerB);
    await tester.pumpAndSettle();
    expect(find.descendant(of: learnerB, matching: selected), findsOneWidget);
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
    expect(find.text('Lessons'), findsOneWidget);
    expect(find.text('Learner B'), findsOneWidget);

    await tester.tap(find.byTooltip('Learner menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    for (final field in [email, password]) {
      final input = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(input).controller.text, isEmpty);
    }
  });

  testWidgets('demo learners can be selected, confirmed, and switched', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 884));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await mountMock(tester);
    await tester.tap(chooseDemo);
    await tester.pumpAndSettle();

    final selectedIcon = find.byIcon(Icons.radio_button_checked);
    final signedInTab = find.widgetWithText(TextButton, 'Signed-in variant');
    expect(tester.widget<TextButton>(signedInTab).onPressed, isNull);
    expect(learnerA, findsOneWidget);
    expect(learnerB, findsOneWidget);
    expect(
      find.descendant(of: learnerA, matching: selectedIcon),
      findsOneWidget,
    );
    expect(tester.getRect(continueButton).left, 16);
    expect(tester.getRect(continueButton).right, 374);

    await tester.tap(learnerB);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: learnerB, matching: selectedIcon),
      findsOneWidget,
    );
    expect(find.descendant(of: learnerA, matching: selectedIcon), findsNothing);

    await tester.tap(continueButton);
    await tester.pumpAndSettle();
    expect(find.text('Lessons'), findsOneWidget);
    expect(find.text('Learner B'), findsOneWidget);
    expect(find.text('Learner A'), findsNothing);

    await tester.tap(find.byTooltip('Learner menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch learner'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Any unsynced work'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Learner B'), findsOneWidget);

    await tester.tap(find.byTooltip('Learner menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch learner'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Switch'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: learnerA, matching: selectedIcon),
      findsOneWidget,
    );
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
    expect(find.text('Lessons'), findsOneWidget);
    expect(find.text('Learner A'), findsOneWidget);
    expect(find.text('Learner B'), findsNothing);
  });

  testWidgets('all learner controls fit in the scrollable compact layout', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 260));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await mountMock(tester);
    await tester.ensureVisible(chooseDemo);
    await tester.pumpAndSettle();
    await tester.tap(chooseDemo);
    await tester.pumpAndSettle();

    await tester.ensureVisible(continueButton);
    await tester.pumpAndSettle();
    expect(continueButton.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a new app instance restores the verified learner online or offline',
    (tester) async {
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
      await tester.tap(chooseDemo);
      await tester.pumpAndSettle();
      await tester.tap(learnerB);
      await tester.pumpAndSettle();
      await tester.tap(continueButton);
      await tester.pumpAndSettle();
      expect(find.text('Lessons'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(build());
      await tester.pumpAndSettle();
      expect(find.text('Lessons'), findsOneWidget);
      expect(find.text('Learner B'), findsOneWidget);
      expect(signIn, findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(build(offline: true));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Offline — showing downloaded content.'),
        findsOneWidget,
      );
      expect(find.text('Learner B'), findsOneWidget);
    },
  );

  testWidgets(
    'an unsolicited private initial route still shows the login gate',
    (tester) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.defaultRouteNameTestValue = '/private/lesson/untrusted';
      addTearDown(dispatcher.clearDefaultRouteNameTestValue);

      await mountMock(tester);
      expect(signIn, findsOneWidget);
      expect(find.text('Lessons'), findsNothing);
    },
  );

  testWidgets('resuming after the lease expires locks private UI', (
    tester,
  ) async {
    final clock = TestClock();
    await tester.pumpWidget(
      app.createMockApp(
        clock: clock,
        clientStorage: InMemoryCredentialStorage(),
        serverStorage: InMemoryCredentialStorage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(chooseDemo);
    await tester.pumpAndSettle();
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
    expect(find.text('Lessons'), findsOneWidget);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    clock.time = clock.time.add(const Duration(hours: 24));
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(find.text('Lessons'), findsNothing);
    expect(find.text('Your session ended. Sign in again.'), findsOneWidget);
  });
}
