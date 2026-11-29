enum LessonMode { online, offline, empty, error }

enum LessonFigure { airfoil }

typedef LocalQuizScore = ({int correct, int total});

class Lesson {
  Lesson({
    required this.id,
    required this.revision,
    required this.title,
    required this.description,
    required List<QuizQuestion> questions,
    List<LessonSection> sections = const [],
    this.figure,
  }) : questions = List.unmodifiable(questions),
       sections = List.unmodifiable(sections);

  final String id;
  final int revision;
  final String title;
  final String description;
  final List<QuizQuestion> questions;
  final List<LessonSection> sections;
  final LessonFigure? figure;

  LocalQuizScore? scoreAnswers(Map<String, int> answers) {
    if (questions.isEmpty ||
        questions.any((question) => question.correctOption == null)) {
      return null;
    }
    return (
      correct: questions
          .where((question) => answers[question.id] == question.correctOption)
          .length,
      total: questions.length,
    );
  }

  Lesson copyWith({
    String? id,
    int? revision,
    String? title,
    String? description,
    List<QuizQuestion>? questions,
    List<LessonSection>? sections,
    LessonFigure? figure,
  }) => Lesson(
    id: id ?? this.id,
    revision: revision ?? this.revision,
    title: title ?? this.title,
    description: description ?? this.description,
    questions: questions ?? this.questions,
    sections: sections ?? this.sections,
    figure: figure ?? this.figure,
  );
}

class LessonSection {
  const LessonSection({required this.title, required this.body});

  final String title;
  final String body;

  LessonSection copyWith({String? title, String? body}) =>
      LessonSection(title: title ?? this.title, body: body ?? this.body);
}

class QuizQuestion {
  QuizQuestion({
    required this.id,
    required this.prompt,
    required List<String> options,
    this.correctOption,
  }) : options = List.unmodifiable(options);

  final String id;
  final String prompt;
  final List<String> options;
  final int? correctOption;

  QuizQuestion copyWith({
    String? id,
    String? prompt,
    List<String>? options,
    int? correctOption,
  }) => QuizQuestion(
    id: id ?? this.id,
    prompt: prompt ?? this.prompt,
    options: options ?? this.options,
    correctOption: correctOption ?? this.correctOption,
  );
}

class LessonDraft {
  LessonDraft({
    required this.lesson,
    this.position = 0,
    Map<String, int> answers = const {},
  }) : answers = Map.unmodifiable(answers);

  final Lesson lesson;
  final int position;
  final Map<String, int> answers;

  LessonDraft copyWith({int? position, Map<String, int>? answers}) =>
      LessonDraft(
        lesson: lesson,
        position: position ?? this.position,
        answers: answers ?? this.answers,
      );
}
