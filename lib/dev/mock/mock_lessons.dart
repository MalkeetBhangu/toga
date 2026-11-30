import 'dart:convert';

import '../../data/remote/lesson_api.dart';
import '../../data/remote/lesson_codec.dart';
import '../../domain/lesson.dart';
import 'lesson_seed.g.dart';
import 'mock_server_controls.dart';

final class MockLessonTransport implements LessonTransport {
  MockLessonTransport({int unitsRevision = 1, this.controls})
    : _unitsRevision = unitsRevision,
      _lessons = _loadCatalog(unitsRevision);

  // The assessment kit specifies these indices for each of its quiz revisions.
  static const _correctChoices = [1, 0, 1, 0, 0];
  final MockServerControls? controls;
  int _unitsRevision;
  List<Map<String, Object?>> _lessons;

  void setUnitsRevision(int revision) {
    if (_unitsRevision == revision) return;
    _unitsRevision = revision;
    _lessons = _loadCatalog(revision);
  }

  Map<String, Object?>? latestLesson(Object? id) =>
      _lessons.where((lesson) => lesson['id'] == id).firstOrNull;

  @override
  Future<Object?> fetchLessons(LessonMode mode) async {
    if (controls?.online == false) {
      await Future<void>.delayed(controls!.latency);
      throw const LessonRequestException(offline: true);
    }
    await Future<void>.delayed(controls?.latency ?? Duration.zero);
    return switch (mode) {
      LessonMode.online => _lessons,
      LessonMode.empty => const <Object>[],
      LessonMode.offline => throw const LessonRequestException(offline: true),
      LessonMode.error => throw const LessonRequestException(),
    };
  }

  static List<Map<String, Object?>> _loadCatalog(int unitsRevision) {
    final fixture = jsonDecode(embeddedLessonSeed);
    if (fixture is! Map<String, Object?> || fixture['lessons'] is! List) {
      throw const FormatException('Invalid lesson seed.');
    }
    final revisions = (fixture['lessons'] as List)
        .whereType<Map<String, Object?>>()
        .where(
          (entry) => switch (entry['lesson_id']) {
            'lesson-units' => entry['content_revision'] == unitsRevision,
            'lesson-practice' => entry['content_revision'] == 1,
            _ => false,
          },
        );
    final catalog = LessonCodec.decodeList(
      revisions.map(_adaptLesson).toList(),
    );
    if (catalog.length != 2) {
      throw const FormatException('Expected the two assessment lessons.');
    }
    return List.unmodifiable(catalog.map(LessonCodec.encode));
  }

  static Map<String, Object?> _adaptLesson(Map<String, Object?> entry) {
    final questions = entry['questions'];
    if (questions is! List || questions.length != _correctChoices.length) {
      throw const FormatException('Invalid lesson questions.');
    }

    return {
      'id': entry['lesson_id'],
      'revision': entry['content_revision'],
      'title': entry['title'],
      'description': entry['body'],
      'questions': [
        for (final (index, question) in questions.indexed)
          _adaptQuestion(question, _correctChoices[index]),
      ],
    };
  }

  static Map<String, Object?> _adaptQuestion(Object? question, int correct) {
    if (question is! Map<String, Object?> || question['options'] is! List) {
      throw const FormatException('Invalid question or options.');
    }
    final options = question['options'] as List;
    return {
      'id': question['question_id'],
      'prompt': question['prompt'],
      'options': [
        for (final (index, option) in options.indexed)
          _optionText(index, option),
      ],
      'correctOption': correct,
    };
  }

  static Object? _optionText(int index, Object? option) {
    // The app stores selection indices. Require the kit's option ID to match.
    if (option is! Map<String, Object?> || option['id'] != '$index') {
      throw const FormatException('Invalid assessment option ID.');
    }
    return option['text'];
  }
}
