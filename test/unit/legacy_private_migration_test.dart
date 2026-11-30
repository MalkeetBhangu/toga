import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:toga/data/local/legacy_private_migration.dart';
import 'package:toga/data/local/lesson_store.dart';
import 'package:toga/domain/learner.dart';
import 'package:toga/domain/lesson.dart';
import 'package:toga/domain/session.dart';

import '../support/auth_fakes.dart';

void main() {
  final lesson = Lesson(
    id: 'lesson-units',
    revision: 1,
    title: 'Units',
    description: 'Fixture lesson',
    questions: [
      for (var index = 1; index <= 5; index++)
        QuizQuestion(
          id: 'r1-u$index',
          prompt: 'Question $index',
          options: const [
            Option(id: '0', text: 'A'),
            Option(id: '1', text: 'B'),
            Option(id: '2', text: 'C'),
          ],
        ),
    ],
  );
  final session = Session(
    id: 'session-learner_a',
    learner: const Learner(id: 'learner_a', name: 'Learner A'),
    privateAccessUntil: DateTime.utc(2026, 11, 29),
  );

  String legacyRecord({String owner = 'learner_a'}) => jsonEncode({
    'storage': 'ordinary_preferences',
    'schema_version': 1,
    // Deliberately supplied to prove migration never treats it as a session.
    'refresh_token': 'untrusted-legacy-refresh',
    'draft': {
      'owner': owner,
      'lesson_id': 'lesson-units',
      'content_revision': 1,
      'position': 2,
      'answers': {'r1-u1': '1', 'r1-u2': '0'},
    },
    'outbox': [],
  });

  test(
    'migrates a matching draft after authentication and removes plaintext',
    () async {
      final legacy = _LegacySource(legacyRecord());
      final storage = InMemoryCredentialStorage();
      final result = await LegacyPrivateMigration(
        legacy,
        LessonStore(storage),
      ).migrateFor(session, [lesson]);

      expect(result, LegacyMigrationResult.migrated);
      expect(legacy.value, isNull);
      final draft = (await LessonStore(
        storage,
      ).readDrafts('learner_a'))['lesson-units'];
      expect(draft?.position, 2);
      expect(draft?.answers, {'r1-u1': 1, 'r1-u2': 0});
      expect(
        storage.values.values.join(),
        isNot(contains('untrusted-legacy-refresh')),
      );
    },
  );

  test('never imports a different learner’s private draft', () async {
    final legacy = _LegacySource(legacyRecord(owner: 'learner_b'));
    final storage = InMemoryCredentialStorage();
    final result = await LegacyPrivateMigration(
      legacy,
      LessonStore(storage),
    ).migrateFor(session, [lesson]);

    expect(result, LegacyMigrationResult.deferred);
    expect(legacy.value, isNotNull);
    expect(await LessonStore(storage).readDrafts('learner_a'), isEmpty);
  });

  test(
    'discards a corrupt legacy record without fabricating progress',
    () async {
      final legacy = _LegacySource('{not-json');
      final storage = InMemoryCredentialStorage();
      final result = await LegacyPrivateMigration(
        legacy,
        LessonStore(storage),
      ).migrateFor(session, [lesson]);

      expect(result, LegacyMigrationResult.discarded);
      expect(legacy.value, isNull);
      expect(await LessonStore(storage).readDrafts('learner_a'), isEmpty);
    },
  );
}

final class _LegacySource implements LegacyPrivateStorage {
  _LegacySource(this.value);

  String? value;

  @override
  Future<void> deleteLegacyRecord() async => value = null;

  @override
  Future<String?> readLegacyRecord() async => value;
}
