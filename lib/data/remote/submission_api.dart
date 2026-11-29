import '../../domain/submission.dart';

abstract interface class SubmissionTransport {
  Future<Object?> submit(
    String accessToken,
    Map<String, Object?> payload, {
    required String idempotencyKey,
  });
}

final class SubmissionFailure implements Exception {
  const SubmissionFailure(this.status, {this.retryAfter, this.code});

  final int status;
  final Duration? retryAfter;
  final String? code;
}

final class SubmissionApi {
  SubmissionApi(this._transport);

  final SubmissionTransport _transport;

  Future<SubmissionAck> submit(
    String token,
    SubmissionSnapshot snapshot,
  ) async {
    final response = await _transport.submit(
      token,
      encodeSubmission(snapshot),
      idempotencyKey: snapshot.operationKey,
    );
    if (response is! Map<String, Object?> ||
        response['session_id'] != snapshot.sessionId ||
        response['user_id'] != snapshot.learnerId ||
        response['lesson_id'] != snapshot.lessonId ||
        response['content_revision'] != snapshot.revision ||
        response['accepted_count'] != snapshot.answers.length ||
        response['status'] != 'accepted' ||
        response['submission_id'] is! String ||
        (response['submission_id'] as String).trim().isEmpty ||
        response['score'] is! int ||
        response['total'] is! int ||
        (response['score'] as int) < 0 ||
        (response['total'] as int) != snapshot.answers.length ||
        (response['score'] as int) > (response['total'] as int)) {
      throw const FormatException('Invalid submission acknowledgement.');
    }
    return SubmissionAck(
      receiptId: response['submission_id'] as String,
      score: response['score'] as int,
      total: response['total'] as int,
    );
  }
}

Map<String, Object?> encodeSubmission(SubmissionSnapshot snapshot) => {
  'session_id': snapshot.sessionId,
  'lesson_id': snapshot.lessonId,
  'content_revision': snapshot.revision,
  'answers': {
    for (final entry in snapshot.answers.entries) entry.key: '${entry.value}',
  },
};
