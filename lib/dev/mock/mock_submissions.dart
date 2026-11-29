import 'dart:convert';

import '../../core/errors.dart';
import '../../data/remote/lesson_codec.dart';
import '../../data/remote/submission_api.dart';
import '../../data/secure/token_store.dart';
import '../../domain/lesson.dart';
import 'mock_auth_server.dart';
import 'mock_lessons.dart';

final class MockSubmissionTransport implements SubmissionTransport {
  MockSubmissionTransport(
    this._auth,
    this._lessons,
    this._storage, {
    required this.offline,
  });

  final MockAuthServer _auth;
  final MockLessonTransport _lessons;
  final SecureCredentialStorage _storage;
  final bool offline;
  Future<void> _tail = Future<void>.value();

  @override
  Future<Object?> submit(
    String accessToken,
    Map<String, Object?> payload, {
    required String idempotencyKey,
  }) {
    final request = _tail.then(
      (_) => _submit(accessToken, payload, idempotencyKey),
    );
    _tail = request.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return request;
  }

  Future<Map<String, Object?>> _submit(
    String token,
    Map<String, Object?> payload,
    String idempotencyKey,
  ) async {
    if (offline) throw const SubmissionFailure(503);
    final learnerId = _auth.ownerOfAccessToken(token);
    if (learnerId == null) {
      throw const AuthException(
        AuthFailureReason.sessionExpired,
        'Your session ended.',
      );
    }
    if (payload['session_id'] != 'session-$learnerId') {
      throw const SubmissionFailure(403);
    }
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(idempotencyKey)) {
      throw const SubmissionFailure(422);
    }

    final key = 'toga.mock.receipt.$learnerId.$idempotencyKey';
    final previous = await _storage.read(key);
    final encoded = jsonEncode(payload);
    if (previous != null) {
      final record = jsonDecode(previous);
      if (record is! Map<String, Object?> ||
          record['body'] != encoded ||
          record['ack'] is! Map<String, Object?>) {
        throw const SubmissionFailure(409, code: 'IDEMPOTENCY_CONFLICT');
      }
      return (record['ack'] as Map).cast<String, Object?>();
    }

    final latest = _lessons.latestLesson(payload['lesson_id']);
    if (latest == null) throw const SubmissionFailure(422);
    final lesson = LessonCodec.decode(latest);
    if (lesson.revision != payload['content_revision']) {
      throw const SubmissionFailure(409, code: 'STALE_CONTENT');
    }
    final answers = payload['answers'];
    if (answers is! Map<String, Object?> ||
        answers.length != lesson.questions.length) {
      throw const SubmissionFailure(422);
    }
    for (final question in lesson.questions) {
      final answer = answers[question.id];
      final option = int.tryParse(answer is String ? answer : '');
      if (option == null || option < 0 || option >= question.options.length) {
        throw const SubmissionFailure(422);
      }
    }
    final ack = _ack(payload, learnerId, idempotencyKey, lesson);
    await _storage.write(key, jsonEncode({'body': encoded, 'ack': ack}));
    return ack;
  }

  Map<String, Object?> _ack(
    Map<String, Object?> payload,
    String learnerId,
    String operationKey,
    Lesson lesson,
  ) => {
    'submission_id': 'submission-$operationKey',
    'session_id': payload['session_id'],
    'user_id': learnerId,
    'lesson_id': payload['lesson_id'],
    'content_revision': payload['content_revision'],
    'accepted_count': lesson.questions.length,
    'score': lesson.questions.where((question) {
      final answer = (payload['answers'] as Map<String, Object?>)[question.id];
      return answer == '${question.correctOption}';
    }).length,
    'total': lesson.questions.length,
    'status': 'accepted',
  };
}
