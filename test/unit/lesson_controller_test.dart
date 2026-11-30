import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:toga/controllers/lesson_controller.dart';
import 'package:toga/data/local/lesson_store.dart';
import 'package:toga/data/remote/lesson_api.dart';
import 'package:toga/data/secure/token_store.dart';
import 'package:toga/domain/learner.dart';
import 'package:toga/domain/lesson.dart';
import 'package:toga/domain/session.dart';
import 'package:toga/repositories/lesson_repository.dart';

import '../support/auth_fakes.dart';

void main() {
  test(
    'a pending save cannot restore the old learner after sign-out',
    () async {
      final clock = TestClock();
      final storage = _DelayedDraftStorage();
      final controller = LessonController(
        LessonRepository(LessonApi(_LessonTransport()), LessonStore(storage)),
        clock,
        initialMode: LessonMode.online,
      );
      addTearDown(controller.dispose);
      Session session(String id) => Session(
        learner: Learner(id: id, name: id),
        privateAccessUntil: clock.now().add(const Duration(hours: 24)),
      );

      final ready = Completer<void>();
      controller.addListener(() {
        if (!controller.loading && controller.canStudy && !ready.isCompleted) {
          ready.complete();
        }
      });
      controller.setSession(session('a'));
      await ready.future;
      controller.openLesson('lesson', 1);
      controller.startQuiz();
      final save = controller.chooseAnswer(0);
      await storage.writeStarted.future;

      final clear = controller.clearForSignOut('a');
      controller.setSession(session('b'));
      expect(controller.openedDraft, isNull);
      storage.allowWrite.complete();
      await save;
      expect(await clear, isTrue);
      expect(
        storage.inner.values.keys.any((key) => key.endsWith('.a')),
        isFalse,
      );
      expect(controller.draftFor('lesson'), isNull);
    },
  );

  test(
    'an updated catalog pins existing answers until an explicit reset',
    () async {
      final clock = TestClock();
      final transport = _LessonTransport();
      final controller = LessonController(
        LessonRepository(
          LessonApi(transport),
          LessonStore(InMemoryCredentialStorage()),
        ),
        clock,
        initialMode: LessonMode.online,
      );
      final ready = Completer<void>();
      controller.addListener(() {
        if (!controller.loading &&
            controller.feed != null &&
            controller.canStudy &&
            !ready.isCompleted) {
          ready.complete();
        }
      });
      addTearDown(controller.dispose);
      controller.setSession(
        Session(
          learner: const Learner(id: 'a', name: 'A'),
          privateAccessUntil: clock.now().add(const Duration(hours: 24)),
        ),
      );
      await ready.future;
      controller.openLesson('lesson', 1);
      controller.startQuiz();
      await controller.chooseAnswer(0);
      await controller.moveTo(1);

      controller.closeLesson();
      transport.revision = 2;
      await controller.load(LessonMode.online);
      controller.openLesson('untrusted', 2);
      expect(controller.openedDraft, isNull);
      controller.openLesson('lesson', 2);
      controller.startQuiz();
      expect(controller.openedDraft?.lesson.revision, 1);
      expect(controller.openedDraft?.answers, {'q1-1': 0});
      expect(controller.openedDraft?.position, 1);
      expect(controller.newerRevision?.revision, 2);

      await controller.startNewRevision();
      expect(controller.openedDraft?.lesson.revision, 2);
      expect(controller.openedDraft?.answers, isEmpty);
      expect(controller.openedDraft?.position, 0);
    },
  );

  test(
    'expiry locks a quiz and prevents answer edits while preserving draft',
    () async {
      final clock = TestClock();
      final storage = InMemoryCredentialStorage();
      final controller = LessonController(
        LessonRepository(LessonApi(_LessonTransport()), LessonStore(storage)),
        clock,
        initialMode: LessonMode.online,
      );
      addTearDown(controller.dispose);
      final ready = Completer<void>();
      controller.addListener(() {
        if (!controller.loading && controller.canStudy && !ready.isCompleted) {
          ready.complete();
        }
      });
      controller.setSession(
        Session(
          learner: const Learner(id: 'a', name: 'A'),
          privateAccessUntil: clock.now().add(const Duration(hours: 24)),
        ),
      );
      await ready.future;
      controller.openLesson('lesson', 1);
      controller.startQuiz();
      await controller.chooseAnswer(0);

      controller.lockPrivateAccess();

      expect(controller.quizOpen, isTrue);
      expect(controller.canStudy, isFalse);
      expect(controller.openedDraft?.answers, {'q1-1': 0});
      await controller.chooseAnswer(1);
      expect(controller.openedDraft?.answers, {'q1-1': 0});
      controller.closeQuiz();
      expect(controller.quizOpen, isFalse);
      expect(controller.openedLesson, isNull);
    },
  );

  test(
    'an unread catalog shows offline empty and invalid responses show failed',
    () async {
      final transport = _LessonTransport()..invalid = true;
      final repository = LessonRepository(
        LessonApi(transport),
        LessonStore(InMemoryCredentialStorage()),
      );
      final offline = await repository.load(LessonMode.offline);
      expect(offline.offline, isTrue);
      expect(offline.lessons, isEmpty);
      expect(offline.failed, isFalse);

      final invalid = await repository.load(LessonMode.online);
      expect(invalid.failed, isTrue);
      expect(invalid.lessons, isEmpty);
    },
  );
}

final class _DelayedDraftStorage implements SecureCredentialStorage {
  final inner = InMemoryCredentialStorage();
  final writeStarted = Completer<void>();
  final allowWrite = Completer<void>();

  @override
  Future<void> delete(String key) => inner.delete(key);

  @override
  Future<String?> read(String key) => inner.read(key);

  @override
  Future<void> write(String key, String value) async {
    if (key.endsWith('.a')) {
      writeStarted.complete();
      await allowWrite.future;
    }
    await inner.write(key, value);
  }
}

final class _LessonTransport implements LessonTransport {
  int revision = 1;
  bool invalid = false;

  @override
  Future<Object?> fetchLessons(LessonMode mode) async => [
    {
      'id': 'lesson',
      'revision': revision,
      'title': 'Lesson',
      'description': 'Description',
      'questions': [
        for (var index = 1; index <= (invalid ? 4 : 5); index++)
          {
            'id': 'q$revision-$index',
            'prompt': 'Question $index',
            'options': ['A', 'B'],
          },
      ],
    },
  ];
}
