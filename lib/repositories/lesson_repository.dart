import '../data/local/lesson_store.dart';
import '../data/remote/lesson_api.dart';
import '../domain/lesson.dart';

typedef LessonFeed = ({
  List<Lesson> lessons,
  bool cached,
  bool offline,
  bool failed,
});

final class LessonRepository {
  LessonRepository(this._api, this._store);

  final LessonApi _api;
  final LessonStore _store;
  Future<void> _draftTail = Future<void>.value();
  Future<void> _catalogTail = Future<void>.value();
  int _catalogRequest = 0;

  Future<LessonFeed> load(LessonMode mode) async {
    final request = ++_catalogRequest;
    if (mode != LessonMode.offline) {
      try {
        final lessons = await _api.fetch(mode);
        if (lessons.isNotEmpty) {
          final saved = _catalogTail.then((_) async {
            if (request == _catalogRequest) await _store.saveCatalog(lessons);
          });
          _catalogTail = saved.then<void>(
            (_) {},
            onError: (Object _, StackTrace _) {},
          );
          try {
            await saved;
            return (
              lessons: lessons,
              cached: true,
              offline: false,
              failed: false,
            );
          } on Exception {
            return (
              lessons: lessons,
              cached: false,
              offline: false,
              failed: false,
            );
          }
        }
        return (lessons: lessons, cached: false, offline: false, failed: false);
      } on LessonRequestException catch (error) {
        return _cached(offline: error.offline, failed: !error.offline);
      }
    }
    return _cached(offline: true, failed: false);
  }

  Future<LessonFeed> _cached({
    required bool offline,
    required bool failed,
  }) async {
    try {
      await _catalogTail;
      return (
        lessons: await _store.readCatalog(),
        cached: true,
        offline: offline,
        failed: failed,
      );
    } on Exception {
      return (
        lessons: const <Lesson>[],
        cached: false,
        offline: offline,
        failed: true,
      );
    }
  }

  Future<Map<String, LessonDraft>> loadDrafts(String learnerId) =>
      _serializeDraft(() => _store.readDrafts(learnerId));

  Future<void> saveDrafts(String learnerId, Map<String, LessonDraft> drafts) =>
      _serializeDraft(() => _store.saveDrafts(learnerId, drafts));

  Future<void> clearDrafts(String learnerId) =>
      _serializeDraft(() => _store.clearDrafts(learnerId));

  Future<void> clearCachedCatalog() async {
    await _catalogTail;
    await _store.clearCatalog();
  }

  Future<T> _serializeDraft<T>(Future<T> Function() action) {
    final result = _draftTail.then((_) => action());
    _draftTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }
}
