import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toga/app/app.dart';
import 'package:toga/data/secure/platform_credential_storage.dart';
import 'package:toga/main.dart' as app;

void main() {
  final emailField = find.byType(TextFormField).first;
  final passwordField = find.byType(TextFormField).last;
  final signIn = find.widgetWithText(FilledButton, 'Sign in');
  final forgotPassword = find.widgetWithText(TextButton, 'Forgot password?');
  final demoLearner = find.widgetWithText(
    OutlinedButton,
    'Choose a demo learner',
  );

  testWidgets('main.dart launches the working debug login', (tester) async {
    const storage = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    const study = MethodChannel('toga/study_storage');
    final messenger = tester.binding.defaultBinaryMessenger;
    final values = <String, String>{};
    messenger.setMockMethodCallHandler(storage, (call) async {
      final key = call.arguments['key'] as String;
      switch (call.method) {
        case 'read':
          return values[key];
        case 'write':
          values[key] = call.arguments['value'] as String;
        case 'delete':
          values.remove(key);
        default:
          fail('Unexpected secure storage method: ${call.method}');
      }
      return null;
    });
    messenger.setMockMethodCallHandler(study, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(storage, null));
    addTearDown(() => messenger.setMockMethodCallHandler(study, null));

    app.main();
    await tester.pumpAndSettle();

    expect(find.text('TOGA Offline Quiz'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(emailField, findsOneWidget);
    expect(passwordField, findsOneWidget);
    expect(signIn, findsOneWidget);

    await tester.tap(demoLearner);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Lessons'), findsOneWidget);
    expect(find.text('Learner A'), findsOneWidget);
  });

  testWidgets('Android study saves wait for the disk flush', (tester) async {
    const storage = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    const study = MethodChannel('toga/study_storage');
    final messenger = tester.binding.defaultBinaryMessenger;
    final disk = Completer<void>();
    final calls = <String>[];
    messenger.setMockMethodCallHandler(storage, (call) async {
      calls.add(call.method);
      return null;
    });
    messenger.setMockMethodCallHandler(study, (call) async {
      calls.add(call.method);
      await disk.future;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(storage, null));
    addTearDown(() => messenger.setMockMethodCallHandler(study, null));

    var saved = false;
    final write = PlatformCredentialStorage.study()
        .write('test-draft', 'fixture')
        .then((_) => saved = true);
    await tester.pump();
    expect(calls, ['write', 'flush']);
    expect(saved, isFalse);
    disk.complete();
    await write;
    expect(saved, isTrue);
  });

  testWidgets('reference-size layout places the footer below the form', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 884));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const TogaApp());

    final logo = find.byIcon(Icons.flight_takeoff);
    final footer = find.text('Demo environment - mock data');
    expect(tester.getCenter(logo).dx, 195);
    expect(tester.getCenter(logo).dy, closeTo(182, 16));
    expect(tester.getRect(signIn).left, 16);
    expect(tester.getRect(signIn).right, 374);
    expect(tester.getRect(signIn).top, closeTo(568, 16));
    expect(demoLearner.hitTestable(), findsOneWidget);
    expect(tester.getRect(footer).bottom, 860);
  });

  testWidgets('secondary actions show the available demo information', (
    tester,
  ) async {
    await tester.pumpWidget(const TogaApp());

    await tester.tap(forgotPassword);
    await tester.pumpAndSettle();
    expect(
      find.text('Password recovery is unavailable in this demo build.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(demoLearner);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Demo learners will appear here once mock accounts are configured.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('validates required credentials and email format', (
    tester,
  ) async {
    await tester.pumpWidget(const TogaApp());

    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);

    await tester.enterText(emailField, 'learner');
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('password can be revealed and hidden again', (tester) async {
    await tester.pumpWidget(const TogaApp());

    final passwordEditor = find.descendant(
      of: passwordField,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(passwordEditor).obscureText, isTrue);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(tester.widget<EditableText>(passwordEditor).obscureText, isFalse);

    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(tester.widget<EditableText>(passwordEditor).obscureText, isTrue);
  });

  testWidgets('keyboard submission reports the unavailable sign-in', (
    tester,
  ) async {
    await tester.pumpWidget(const TogaApp());

    await tester.enterText(emailField, 'learner@example.com');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(tester.testTextInput.setClientArgs?['obscureText'], isTrue);
    tester.testTextInput.enterText('sample-password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final status = find.text('Sign-in is unavailable in this build.');
    expect(status, findsOneWidget);
    await tester.enterText(passwordField, 'updated-password');
    await tester.pump();
    expect(status, findsNothing);
  });

  testWidgets('login form scrolls on a compact viewport', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 260));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const TogaApp());

    await tester.scrollUntilVisible(
      signIn,
      100,
      scrollable: find.ancestor(of: signIn, matching: find.byType(Scrollable)),
    );
    expect(signIn.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
