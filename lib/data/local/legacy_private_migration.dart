import 'dart:convert';

import '../../domain/lesson.dart';
import '../../domain/session.dart';
import 'lesson_store.dart';

/// An adapter for the old, plaintext preference record. It is deliberately
/// separate from secure storage so legacy credentials can never become a
/// current authenticated session.
abstract interface class LegacyPrivateStorage {
  Future<String?> readLegacyRecord();
  Future<void> deleteLegacyRecord();
}

enum LegacyMigrationResult { noRecord, migrated, deferred, discarded }

final class LegacyPrivateMigration {
  LegacyPrivateMigration(this._legacy, this._drafts);

  final LegacyPrivateStorage _legacy;
  final LessonStore _drafts;

  /// Imports only a valid same-owner draft after an authenticated session
  /// exists. The source record is deleted only after a successful secure write.
  Future<LegacyMigrationResult> migrateFor(
    Session session,
    List<Lesson> availableLessons,
  ) async {
    final raw = await _legacy.readLegacyRecord();
    if (raw == null) return LegacyMigrationResult.noRecord;

    _LegacyDraft legacy;
    try {
      legacy = _LegacyDraft.decode(raw, availableLessons);
    } on FormatException {
      await _legacy.deleteLegacyRecord();
      return LegacyMigrationResult.discarded;
    }

    if (legacy.owner != session.learner.id) {
      return LegacyMigrationResult.deferred;
    }

    final existing = await _drafts.readDrafts(session.learner.id);
    final updated = {...existing};
    updated.putIfAbsent(legacy.draft.lesson.id, () => legacy.draft);
    await _drafts.saveDrafts(session.learner.id, updated);
    await _legacy.deleteLegacyRecord();
    return LegacyMigrationResult.migrated;
  }
}

final class _LegacyDraft {
  const _LegacyDraft({required this.owner, required this.draft});

  final String owner;
  final LessonDraft draft;

  static _LegacyDraft decode(String raw, List<Lesson> lessons) {
    final root = jsonDecode(raw);
    if (root is! Map<String, Object?> ||
        root['schema_version'] != 1 ||
        root['storage'] != 'ordinary_preferences' ||
        root['draft'] is! Map<String, Object?>) {
      throw const FormatException();
    }
    final record = root['draft'] as Map<String, Object?>;
    final owner = _text(record['owner']);
    final lessonId = _text(record['lesson_id']);
    final revision = record['content_revision'];
    final position = record['position'];
    final rawAnswers = record['answers'];
    if (revision is! int ||
        position is! int ||
        rawAnswers is! Map<String, Object?>) {
      throw const FormatException();
    }
    final lesson = lessons
        .where((item) => item.id == lessonId && item.revision == revision)
        .firstOrNull;
    if (lesson == null || position < 0 || position >= lesson.questions.length) {
      throw const FormatException();
    }
    final answers = <String, int>{};
    for (final question in lesson.questions) {
      final optionId = rawAnswers[question.id];
      if (optionId == null) continue;
      final option = int.tryParse(optionId is String ? optionId : '');
      if (option == null || option < 0 || option >= question.options.length) {
        throw const FormatException();
      }
      answers[question.id] = option;
    }
    if (answers.length != rawAnswers.length) throw const FormatException();
    return _LegacyDraft(
      owner: owner,
      draft: LessonDraft(lesson: lesson, position: position, answers: answers),
    );
  }

  static String _text(Object? value) {
    if (value is! String || value.isEmpty) throw const FormatException();
    return value;
  }
}
