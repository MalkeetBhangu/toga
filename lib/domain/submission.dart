import 'lesson.dart';

enum SubmissionRejection { staleContent, invalidAnswers, permissionDenied }

enum SubmissionDelivery { queued, uncertain, busy }

typedef SubmissionProgress = ({int attempt, bool reconciling});

class SubmissionSnapshot {
  SubmissionSnapshot({
    required this.operationKey,
    required this.learnerId,
    required this.sessionId,
    required this.lessonId,
    required this.revision,
    required Map<String, int> answers,
    this.localScore,
  }) : answers = Map.unmodifiable(answers);

  final String operationKey;
  final String learnerId;
  final String sessionId;
  final String lessonId;
  final int revision;
  final Map<String, int> answers;
  final LocalQuizScore? localScore;
}

class SubmissionAck {
  const SubmissionAck({
    required this.receiptId,
    required this.score,
    required this.total,
  });

  final String receiptId;
  final int score;
  final int total;
}

class OutboxItem {
  const OutboxItem({
    required this.snapshot,
    this.ack,
    this.rejection,
    this.delivery = SubmissionDelivery.queued,
  });

  final SubmissionSnapshot snapshot;
  final SubmissionAck? ack;
  final SubmissionRejection? rejection;
  final SubmissionDelivery delivery;

  bool get pending => ack == null && rejection == null;

  OutboxItem copyWith({
    SubmissionAck? ack,
    SubmissionRejection? rejection,
    SubmissionDelivery? delivery,
  }) => OutboxItem(
    snapshot: snapshot,
    ack: ack ?? this.ack,
    rejection: rejection ?? this.rejection,
    delivery: delivery ?? this.delivery,
  );
}
