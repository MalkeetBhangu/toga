import 'dart:convert';

import '../../domain/lesson.dart';
import '../remote/lesson_codec.dart';
import '../secure/token_store.dart';

final class LessonStore {
  LessonStore(this._storage);

  final SecureCredentialStorage _storage;
  static const _catalogKey = 'toga.study.catalog.v1';

  // Keep the verified ID verbatim so case-sensitive identities never collide.
  String _learnerKey(String id) => 'toga.study.drafts.v1.$id';

  Future<List<Lesson>> readCatalog() async {
    final value = await _storage.read(_catalogKey);
    return value == null ? const [] : LessonCodec.decodeList(jsonDecode(value));
  }

  Future<void> saveCatalog(List<Lesson> lessons) => _storage.write(
    _catalogKey,
    jsonEncode(lessons.map(LessonCodec.encode).toList()),
  );

  Future<void> clearCatalog() => _storage.delete(_catalogKey);

  Future<Map<String, LessonDraft>> readDrafts(String learnerId) async {
    final value = await _storage.read(_learnerKey(learnerId));
    if (value == null) return {};
    final records = jsonDecode(value);
    if (records is! Map<String, Object?>) throw const FormatException();
    return records.map((key, value) {
      if (value is! Map<String, Object?>) throw const FormatException();
      final lesson = LessonCodec.decode(value['lesson']);
      final position = value['position'];
      final answers = value['answers'];
      if (key != lesson.id ||
          position is! int ||
          position < 0 ||
          position >= lesson.questions.length ||
          answers is! Map<String, Object?>) {
        throw const FormatException();
      }
      final validAnswers = <String, int>{};
      for (final question in lesson.questions) {
        final answer = answers[question.id];
        if (answer == null) continue;
        if (answer is! int || answer < 0 || answer >= question.options.length) {
          throw const FormatException();
        }
        validAnswers[question.id] = answer;
      }
      if (validAnswers.length != answers.length) throw const FormatException();
      return MapEntry(
        key,
        LessonDraft(lesson: lesson, position: position, answers: validAnswers),
      );
    });
  }

  Future<void> saveDrafts(String learnerId, Map<String, LessonDraft> drafts) =>
      _storage.write(
        _learnerKey(learnerId),
        jsonEncode({
          for (final entry in drafts.entries)
            entry.key: {
              'lesson': LessonCodec.encode(entry.value.lesson),
              'position': entry.value.position,
              'answers': entry.value.answers,
            },
        }),
      );

  Future<void> clearDrafts(String learnerId) =>
      _storage.delete(_learnerKey(learnerId));
}
