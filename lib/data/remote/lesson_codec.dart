import '../../domain/lesson.dart';

abstract final class LessonCodec {
  static final _id = RegExp(r'^[a-zA-Z0-9_-]+$');

  static List<Lesson> decodeList(Object? value) {
    if (value is! List || value.length > 2) throw const FormatException();
    final lessons = value.map(decode).toList(growable: false);
    if (lessons.map((lesson) => lesson.id).toSet().length != lessons.length) {
      throw const FormatException();
    }
    return List.unmodifiable(lessons);
  }

  static Lesson decode(Object? value) {
    if (value is! Map<String, Object?>) throw const FormatException();
    final revision = value['revision'];
    final questions = value['questions'];
    if (revision is! int ||
        revision < 1 ||
        questions is! List ||
        questions.length != 5) {
      throw const FormatException();
    }
    final decodedQuestions = questions.map(_question).toList();
    if (decodedQuestions.map((question) => question.id).toSet().length !=
        questions.length) {
      throw const FormatException();
    }
    final sections = value['sections'];
    if (sections != null && (sections is! List || sections.length > 16)) {
      throw const FormatException();
    }
    final figure = switch (value['figure']) {
      null => null,
      'airfoil' => LessonFigure.airfoil,
      _ => throw const FormatException(),
    };
    return Lesson(
      id: _identifier(value['id']),
      revision: revision,
      title: _text(value['title']),
      description: _text(value['description']),
      questions: decodedQuestions,
      sections: sections is List ? sections.map(_section).toList() : const [],
      figure: figure,
    );
  }

  static LessonSection _section(Object? value) {
    if (value is! Map<String, Object?>) throw const FormatException();
    return LessonSection(
      title: _text(value['title']),
      body: _text(value['body']),
    );
  }

  static QuizQuestion _question(Object? value) {
    if (value is! Map<String, Object?>) throw const FormatException();
    final options = value['options'];
    if (options is! List || options.length < 2 || options.length > 8) {
      throw const FormatException();
    }
    final correctOption = value['correctOption'];
    if (correctOption != null &&
        (correctOption is! int ||
            correctOption < 0 ||
            correctOption >= options.length)) {
      throw const FormatException();
    }
    return QuizQuestion(
      id: _identifier(value['id']),
      prompt: _text(value['prompt']),
      options: [
        for (final (index, option) in options.indexed)
          switch (option) {
            String text => Option(id: '$index', text: _text(text)),
            Map<String, Object?> record => Option(
              id: _identifier(record['id']),
              text: _text(record['text']),
            ),
            _ => throw const FormatException(),
          },
      ],
      correctOption: correctOption as int?,
    );
  }

  static String _text(Object? value) {
    if (value is! String || value.trim().isEmpty) throw const FormatException();
    return value;
  }

  static String _identifier(Object? value) {
    final id = _text(value);
    if (!_id.hasMatch(id)) throw const FormatException();
    return id;
  }

  static Map<String, Object?> encode(Lesson lesson) => {
    'id': lesson.id,
    'revision': lesson.revision,
    'title': lesson.title,
    'description': lesson.description,
    if (lesson.figure case final figure?) 'figure': figure.name,
    if (lesson.sections.isNotEmpty)
      'sections': [
        for (final section in lesson.sections)
          {'title': section.title, 'body': section.body},
      ],
    'questions': [
      for (final question in lesson.questions)
        {
          'id': question.id,
          'prompt': question.prompt,
          'options': [
            for (final option in question.options)
              {'id': option.id, 'text': option.text},
          ],
          if (question.correctOption case final option?)
            'correctOption': option,
        },
    ],
  };
}
