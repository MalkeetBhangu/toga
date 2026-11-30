import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/clock.dart';
import '../domain/lesson.dart';
import '../domain/session.dart';
import '../domain/submission.dart';
import '../repositories/lesson_repository.dart';
import '../repositories/submission_repository.dart';

final class LessonController extends ChangeNotifier {
  LessonController(
    this._repository,
    this._clock, {
    required this.initialMode,
    SubmissionRepository? submissions,
  }) : _submissions = submissions,
       _mode = initialMode;

  final LessonRepository _repository;
  final Clock _clock;
  final SubmissionRepository? _submissions;
  final LessonMode initialMode;
  LessonMode _mode;
  LessonFeed? _feed;
  Session? _session;
  Map<String, LessonDraft> _drafts = {};
  Map<String, OutboxItem> _outbox = {};
  Lesson? _opened;
  bool _quizOpen = false;
  bool _lockedQuizOpen = false;
  bool _privateLocked = false;
  bool _reviewOpen = false;
  bool _editingReview = false;
  bool _submitting = false;
  bool _loading = false;
  bool _saving = false;
  bool _draftsReady = false;
  bool _disposed = false;
  bool _hadPendingSubmissionAtSessionEnd = false;
  Timer? _leaseTicker;
  String? _progressError;
  String? _submissionError;
  String? _activeSubmissionKey;
  SubmissionProgress? _submissionProgress;
  int _generation = 0;
  int _request = 0;

  LessonMode get mode => _mode;
  LessonFeed? get feed => _feed;
  bool get loading => _loading;
  bool get saving => _saving;
  Lesson? get openedLesson => _opened;
  bool get quizOpen => _lockedQuizOpen || (_quizOpen && canStudy);
  bool get reviewOpen => _reviewOpen && canStudy;
  bool get editingReview => _editingReview;
  bool get submitting => _submitting;
  bool get hadPendingSubmissionAtSessionEnd =>
      _hadPendingSubmissionAtSessionEnd;
  String? get submissionError => _submissionError;
  OutboxItem? get openedSubmission => submissionFor(_opened?.id);
  SubmissionProgress? get reviewSubmissionProgress =>
      openedSubmission?.snapshot.operationKey == _activeSubmissionKey
      ? _submissionProgress
      : null;
  bool get canSubmit =>
      _submissions != null &&
      !_submitting &&
      !_saving &&
      reviewOpen &&
      (openedSubmission?.pending ?? _allAnswered) &&
      (openedSubmission == null || _canSync);
  bool get _allAnswered {
    final draft = openedDraft;
    return draft != null &&
        draft.lesson.questions.every(
          (question) => draft.answers.containsKey(question.id),
        );
  }

  bool get _canSync => !_loading && _feed?.offline == false;

  OutboxItem? submissionFor(String? lessonId) =>
      canStudy ? _outbox[lessonId] : null;
  String? get progressError => _progressError;
  Duration? get leaseRemaining =>
      _session?.privateAccessUntil.difference(_clock.now());
  bool get canStudy =>
      !_privateLocked &&
      _draftsReady &&
      (_session?.allowsPrivateAccessAt(_clock.now()) ?? false);
  int get unsyncedAnswerCount {
    final lessonIds = {..._drafts.keys, ..._outbox.keys};
    var count = 0;
    for (final lessonId in lessonIds) {
      final draft = _drafts[lessonId];
      final submission = _outbox[lessonId];
      if (submission?.ack != null &&
          (draft == null ||
              draft.lesson.revision <= submission!.snapshot.revision)) {
        continue;
      }
      count +=
          draft?.answers.length ?? submission?.snapshot.answers.length ?? 0;
    }
    return count;
  }

  LessonDraft? get openedDraft {
    final lesson = _opened;
    if (lesson == null) return null;
    if (_lockedQuizOpen && !_privateLocked) return LessonDraft(lesson: lesson);
    return draftFor(lesson.id) ?? LessonDraft(lesson: lesson);
  }

  Lesson? get newerRevision {
    final draft = openedDraft;
    final latest = _opened;
    return draft != null &&
            latest != null &&
            latest.revision > draft.lesson.revision
        ? latest
        : null;
  }

  LessonDraft? draftFor(String lessonId) =>
      canStudy || _lockedQuizOpen ? _drafts[lessonId] : null;

  Future<bool> hasPendingSubmissionFor(String learnerId) async {
    if (_outbox.values.any((item) => item.pending)) return true;
    final entries = await _submissions?.load(learnerId);
    return entries?.values.any((item) => item.pending) ?? false;
  }

  void setSession(Session? session) {
    final previous = _session;
    if (previous != null && session == null) {
      _hadPendingSubmissionAtSessionEnd = _outbox.values.any(
        (item) => item.pending,
      );
    } else if (session != null) {
      _hadPendingSubmissionAtSessionEnd = false;
    }
    _session = session;
    _privateLocked = false;
    if (session == null && _lockedQuizOpen) {
      _lockedQuizOpen = false;
      _quizOpen = false;
    }
    if (previous?.learner.id == session?.learner.id) return;
    _generation++;
    _leaseTicker?.cancel();
    _leaseTicker = null;
    _drafts = {};
    _outbox = {};
    _draftsReady = false;
    _progressError = null;
    _opened = null;
    _quizOpen = false;
    _lockedQuizOpen = false;
    _reviewOpen = false;
    _editingReview = false;
    _submitting = false;
    _activeSubmissionKey = null;
    _submissionProgress = null;
    _submissionError = null;
    _saving = false;
    if (session != null) {
      unawaited(_loadDrafts(session.learner.id, _generation));
      unawaited(load(session.isOffline ? LessonMode.offline : initialMode));
    } else {
      unawaited(load(LessonMode.offline));
    }
    notifyListeners();
  }

  Future<void> _loadDrafts(String learnerId, int generation) async {
    try {
      final drafts = await _repository.loadDrafts(learnerId);
      final outbox = await _submissions?.load(learnerId);
      if (!_current(generation)) return;
      _drafts = drafts;
      _outbox = outbox ?? {};
      _draftsReady = true;
      _progressError = null;
    } on Exception {
      if (!_current(generation)) return;
      _progressError =
          'Saved progress could not be read. Try loading it again.';
    }
    notifyListeners();
    resumePendingSubmission();
  }

  void retryProgress() {
    final session = _session;
    if (session != null) {
      unawaited(_loadDrafts(session.learner.id, _generation));
    }
  }

  void refreshLeaseCountdown() {
    if (!_disposed && _session != null) notifyListeners();
  }

  Future<void> load(LessonMode mode) async {
    final request = ++_request;
    _mode = mode;
    _loading = true;
    notifyListeners();
    final feed = await _repository.load(mode);
    if (_disposed || _request != request) return;
    _feed = feed;
    _loading = false;
    _leaseTicker?.cancel();
    _leaseTicker = feed.offline && _session != null
        ? Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners())
        : null;
    notifyListeners();
    resumePendingSubmission();
  }

  Future<void> clearCachedLessons() async {
    await _repository.clearCachedCatalog();
    if (_disposed) return;
    _feed = (
      lessons: const <Lesson>[],
      cached: false,
      offline: true,
      failed: false,
    );
    _opened = null;
    _quizOpen = false;
    _reviewOpen = false;
    notifyListeners();
  }

  void openLesson(String id, int revision) {
    final lesson = _feed?.lessons
        .where((item) => item.id == id && item.revision == revision)
        .firstOrNull;
    if (lesson == null || _loading) return;
    _opened = lesson;
    _quizOpen = false;
    _lockedQuizOpen = false;
    _reviewOpen = false;
    _editingReview = false;
    _submissionError = null;
    notifyListeners();
  }

  void startQuiz() {
    if (_opened == null || !canStudy) return;
    _reviewOpen = openedSubmission != null;
    _quizOpen = !_reviewOpen;
    notifyListeners();
  }

  void startLockedQuiz() {
    if (_opened == null || canStudy) return;
    _lockedQuizOpen = true;
    _quizOpen = false;
    _reviewOpen = false;
    notifyListeners();
  }

  void lockPrivateAccess() {
    if (_disposed) return;
    _privateLocked = true;
    _leaseTicker?.cancel();
    _leaseTicker = null;
    if (_quizOpen || _lockedQuizOpen) {
      _quizOpen = false;
      _lockedQuizOpen = true;
    } else {
      _session = null;
      _drafts = {};
      _outbox = {};
      _draftsReady = false;
      _opened = null;
      _reviewOpen = false;
      _editingReview = false;
    }
    notifyListeners();
  }

  void closeQuiz() {
    _quizOpen = false;
    _lockedQuizOpen = false;
    if (_privateLocked) {
      _session = null;
      _drafts = {};
      _outbox = {};
      _draftsReady = false;
      _opened = null;
      _privateLocked = false;
    }
    _reviewOpen = _editingReview;
    _editingReview = false;
    notifyListeners();
  }

  void closeLesson() {
    _opened = null;
    _quizOpen = false;
    _lockedQuizOpen = false;
    _reviewOpen = false;
    _editingReview = false;
    notifyListeners();
  }

  void showReview() {
    if (!quizOpen || _saving) return;
    _quizOpen = false;
    _reviewOpen = true;
    _editingReview = false;
    notifyListeners();
  }

  void backFromReview() {
    if (_submitting || _saving) return;
    if (openedSubmission != null) {
      closeLesson();
      return;
    }
    _reviewOpen = false;
    _quizOpen = true;
    notifyListeners();
  }

  Future<void> editAnswer(int position) async {
    final draft = openedDraft;
    if (!reviewOpen ||
        draft == null ||
        openedSubmission != null ||
        _submitting ||
        _saving ||
        position < 0 ||
        position >= draft.lesson.questions.length) {
      return;
    }
    final generation = _generation;
    if (!await _save(draft.copyWith(position: position)) ||
        !_current(generation) ||
        !reviewOpen) {
      return;
    }
    _reviewOpen = false;
    _editingReview = true;
    _quizOpen = true;
    notifyListeners();
  }

  Future<void> submitReview() async {
    final session = _session;
    final draft = openedDraft;
    final submissions = _submissions;
    if (!canSubmit || session == null || draft == null || submissions == null) {
      return;
    }
    final generation = _generation;
    bool current() => _current(generation) && canStudy;
    _submitting = true;
    _submissionError = null;
    notifyListeners();
    try {
      final item =
          openedSubmission ??
          await submissions.enqueue(
            session.learner.id,
            draft,
            current,
            sessionId: session.id,
          );
      if (item == null || !current()) return;
      _outbox = {..._outbox, draft.lesson.id: item};
      if (_canSync) await _sync(item, generation);
    } on Exception {
      if (current()) {
        _submissionError = 'The submission could not be saved. Try again.';
      }
    } finally {
      _finishSubmission(generation);
    }
  }

  void resumePendingSubmission() {
    if (!canStudy || !_canSync || _submitting) return;
    final pending = _outbox.values
        .where(
          (item) =>
              item.pending &&
              item.delivery != SubmissionDelivery.busy &&
              !_catalogHasNewerRevision(item),
        )
        .firstOrNull;
    if (pending != null) unawaited(_resume(pending));
  }

  Future<bool> syncOnePendingSubmission() async {
    if (!canStudy || !_canSync || _submitting) return false;
    final pending = _outbox.values
        .where(
          (item) =>
              item.pending &&
              item.delivery != SubmissionDelivery.busy &&
              !_catalogHasNewerRevision(item),
        )
        .firstOrNull;
    if (pending == null) return false;
    await _resume(pending);
    return _outbox[pending.snapshot.lessonId]?.ack != null;
  }

  bool _catalogHasNewerRevision(OutboxItem item) =>
      _feed?.lessons.any(
        (lesson) =>
            lesson.id == item.snapshot.lessonId &&
            lesson.revision > item.snapshot.revision,
      ) ??
      false;

  Future<void> _resume(OutboxItem item) async {
    final generation = _generation;
    _submitting = true;
    _submissionError = null;
    notifyListeners();
    try {
      await _sync(item, generation);
    } on Exception {
      if (_current(generation)) {
        _submissionError = 'Could not save the submission result. Try again.';
      }
    } finally {
      _finishSubmission(generation);
    }
  }

  Future<void> _sync(OutboxItem item, int generation) async {
    bool current() => _current(generation) && canStudy;
    _activeSubmissionKey = item.snapshot.operationKey;
    final updated = await _submissions!.sync(
      item,
      current,
      onProgress: (entry, progress) {
        if (!current()) return;
        _outbox = {..._outbox, entry.snapshot.lessonId: entry};
        _submissionProgress = progress;
        notifyListeners();
      },
    );
    if (current()) _outbox = {..._outbox, item.snapshot.lessonId: updated};
  }

  void _finishSubmission(int generation) {
    if (!_current(generation)) return;
    _submitting = false;
    _activeSubmissionKey = null;
    _submissionProgress = null;
    notifyListeners();
  }

  Future<void> chooseAnswer(int option) async {
    final draft = openedDraft;
    if (!canStudy || !quizOpen || draft == null) return;
    final question = draft.lesson.questions[draft.position];
    if (option < 0 || option >= question.options.length) return;
    await _save(
      draft.copyWith(answers: {...draft.answers, question.id: option}),
    );
  }

  Future<void> moveTo(int position) async {
    final draft = openedDraft;
    if (!canStudy ||
        draft == null ||
        position < 0 ||
        position >= draft.lesson.questions.length) {
      return;
    }
    if (!quizOpen) return;
    await _save(draft.copyWith(position: position));
  }

  Future<bool> startNewRevision() async {
    final latest = newerRevision;
    if (latest == null) return false;
    return _save(LessonDraft(lesson: latest), reset: true);
  }

  Lesson? get replacementForRejectedSubmission {
    final snapshot = openedSubmission?.snapshot;
    if (snapshot == null ||
        openedSubmission?.rejection != SubmissionRejection.staleContent) {
      return null;
    }
    return _feed?.lessons
        .where(
          (lesson) =>
              lesson.id == snapshot.lessonId &&
              lesson.revision > snapshot.revision,
        )
        .firstOrNull;
  }

  Future<void> resetRejectedSubmission() async {
    final replacement = replacementForRejectedSubmission;
    final session = _session;
    if (!reviewOpen || _submitting || replacement == null || session == null) {
      return;
    }
    final generation = _generation;
    _submitting = true;
    notifyListeners();
    try {
      if (!await _save(LessonDraft(lesson: replacement), reset: true) ||
          !_current(generation)) {
        return;
      }
      await _submissions?.discardStale(session.learner.id, replacement.id);
      if (!_current(generation)) return;
      _outbox = {..._outbox}..remove(replacement.id);
      _opened = replacement;
      _reviewOpen = false;
    } on Exception {
      if (_current(generation)) {
        _submissionError = 'The previous submission could not be reset.';
      }
    } finally {
      _finishSubmission(generation);
    }
  }

  Future<void> clearStaleRejections() async {
    final session = _session;
    final submissions = _submissions;
    if (session == null || submissions == null) return;
    final generation = _generation;
    final staleLessonIds = _outbox.entries
        .where(
          (entry) => entry.value.rejection == SubmissionRejection.staleContent,
        )
        .map((entry) => entry.key)
        .toList(growable: false);
    if (staleLessonIds.isEmpty) return;
    for (final lessonId in staleLessonIds) {
      await submissions.discardStale(session.learner.id, lessonId);
      if (!_current(generation)) return;
    }
    _outbox = {..._outbox}
      ..removeWhere(
        (lessonId, item) =>
            staleLessonIds.contains(lessonId) &&
            item.rejection == SubmissionRejection.staleContent,
      );
    _submissionError = null;
    notifyListeners();
  }

  Future<bool> _save(LessonDraft draft, {bool reset = false}) async {
    final session = _session;
    if (!canStudy ||
        session == null ||
        (!quizOpen && !reviewOpen && !reset) ||
        _saving ||
        (_submitting && !reset) ||
        (!reset && openedSubmission != null)) {
      return false;
    }
    final generation = _generation;
    final updated = {..._drafts, draft.lesson.id: draft};
    _saving = true;
    _progressError = null;
    notifyListeners();
    try {
      await _repository.saveDrafts(session.learner.id, updated);
      if (_current(generation)) _drafts = updated;
      return _current(generation);
    } on Exception {
      if (_current(generation)) {
        _progressError = 'Progress was not saved. Try again.';
      }
      return false;
    } finally {
      if (_current(generation)) {
        _saving = false;
        notifyListeners();
      }
    }
  }

  Future<bool> clearForSignOut(String learnerId) async {
    setSession(null);
    try {
      await _repository.clearDrafts(learnerId);
      await _submissions?.clear(learnerId);
      return true;
    } on Exception {
      return false;
    }
  }

  bool _current(int generation) => !_disposed && _generation == generation;

  @override
  void dispose() {
    _disposed = true;
    _leaseTicker?.cancel();
    super.dispose();
  }
}
