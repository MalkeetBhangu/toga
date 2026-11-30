enum SubmissionRejection { staleContent, invalidAnswers, permissionDenied }

enum SubmissionDelivery { queued, uncertain, busy }

enum SubmissionStatus {
  draft,
  pending,
  syncing,
  acknowledged,
  failed,
  stale,
  authRequired,
}

typedef SubmissionProgress = ({int attempt, bool reconciling});

class SubmissionSnapshot {
  SubmissionSnapshot({
    required this.operationKey,
    required this.learnerId,
    required this.sessionId,
    required this.lessonId,
    required this.revision,
    required Map<String, int> answers,
  }) : answers = Map.unmodifiable(answers);

  final String operationKey;
  final String learnerId;
  final String sessionId;
  final String lessonId;
  final int revision;
  final Map<String, int> answers;
}

typedef Ack = SubmissionAck;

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
  OutboxItem({
    required this.snapshot,
    this.ack,
    this.rejection,
    this.delivery = SubmissionDelivery.queued,
    this.status = SubmissionStatus.pending,
    this.attemptCount = 0,
    this.lastErrorCode,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
       updatedAt = updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  final SubmissionSnapshot snapshot;
  final SubmissionAck? ack;
  final SubmissionRejection? rejection;
  final SubmissionDelivery delivery;
  final SubmissionStatus status;
  final int attemptCount;
  final String? lastErrorCode;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get operationKey => snapshot.operationKey;
  String get sessionId => snapshot.sessionId;
  String get ownerId => snapshot.learnerId;
  String get lessonId => snapshot.lessonId;
  int get contentRevision => snapshot.revision;
  Map<String, int> get frozenAnswers => snapshot.answers;

  bool get pending =>
      status == SubmissionStatus.pending || status == SubmissionStatus.syncing;

  OutboxItem copyWith({
    SubmissionAck? ack,
    SubmissionRejection? rejection,
    SubmissionDelivery? delivery,
    SubmissionStatus? status,
    int? attemptCount,
    String? lastErrorCode,
    bool clearLastErrorCode = false,
    DateTime? updatedAt,
  }) => OutboxItem(
    snapshot: snapshot,
    ack: ack ?? this.ack,
    rejection: rejection ?? this.rejection,
    delivery: delivery ?? this.delivery,
    status: status ?? _statusFor(ack, rejection, this.status),
    attemptCount: attemptCount ?? this.attemptCount,
    lastErrorCode: clearLastErrorCode
        ? null
        : lastErrorCode ?? this.lastErrorCode,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  static SubmissionStatus _statusFor(
    SubmissionAck? ack,
    SubmissionRejection? rejection,
    SubmissionStatus current,
  ) {
    if (ack != null) return SubmissionStatus.acknowledged;
    if (rejection == SubmissionRejection.staleContent) {
      return SubmissionStatus.stale;
    }
    if (rejection != null) return SubmissionStatus.failed;
    return current;
  }
}
