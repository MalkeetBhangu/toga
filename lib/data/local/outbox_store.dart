import 'dart:convert';

import '../../domain/submission.dart';
import '../secure/token_store.dart';

final class OutboxStore {
  OutboxStore(this._storage);

  final SecureCredentialStorage _storage;
  String _key(String learnerId) => 'toga.study.outbox.v1.$learnerId';

  Future<Map<String, OutboxItem>> read(String learnerId) async {
    final stored = await _storage.read(_key(learnerId));
    if (stored == null) return {};
    final entries = jsonDecode(stored);
    if (entries is! Map<String, Object?>) throw const FormatException();
    return entries.map((id, value) {
      if (value is! Map<String, Object?> ||
          value['learnerId'] != learnerId ||
          value['lessonId'] != id) {
        throw const FormatException();
      }
      final operationKey = value['operationKey'];
      final sessionId = value['sessionId'];
      final revision = value['revision'];
      final answers = value['answers'];
      final receipt = value['receiptId'];
      final serverScore = value['serverScore'];
      final serverTotal = value['serverTotal'];
      final rejection = value['rejection'];
      final deliveryName = value['delivery'];
      final statusName = value['status'];
      final attemptCount = value['attemptCount'] ?? 0;
      final lastErrorCode = value['lastErrorCode'];
      final createdAt = value['createdAt'];
      final updatedAt = value['updatedAt'];
      if (operationKey is! String ||
          operationKey.isEmpty ||
          (sessionId != null && (sessionId is! String || sessionId.isEmpty)) ||
          revision is! int ||
          revision < 1 ||
          answers is! Map<String, Object?> ||
          answers.values.any((answer) => answer is! int || answer < 0) ||
          (receipt != null && (receipt is! String || receipt.isEmpty)) ||
          (serverScore != null && (serverScore is! int || serverScore < 0)) ||
          (serverTotal != null &&
              (serverTotal is! int || serverTotal != answers.length)) ||
          (receipt != null && rejection != null) ||
          attemptCount is! int ||
          attemptCount < 0 ||
          (lastErrorCode != null && lastErrorCode is! String) ||
          (createdAt != null && createdAt is! String) ||
          (updatedAt != null && updatedAt is! String)) {
        throw const FormatException();
      }
      final blocked = SubmissionRejection.values
          .where((reason) => reason.name == rejection)
          .firstOrNull;
      if (rejection != null && blocked == null) throw const FormatException();
      final delivery = SubmissionDelivery.values
          .where((status) => status.name == deliveryName)
          .firstOrNull;
      if (deliveryName != null && delivery == null) {
        throw const FormatException();
      }
      final storedStatus = SubmissionStatus.values
          .where((status) => status.name == statusName)
          .firstOrNull;
      if (statusName != null && storedStatus == null) {
        throw const FormatException();
      }
      final status =
          storedStatus ??
          (receipt != null
              ? SubmissionStatus.acknowledged
              : blocked == SubmissionRejection.staleContent
              ? SubmissionStatus.stale
              : blocked != null
              ? SubmissionStatus.failed
              : SubmissionStatus.pending);
      return MapEntry(
        id,
        OutboxItem(
          snapshot: SubmissionSnapshot(
            operationKey: operationKey,
            learnerId: learnerId,
            // Old secure records predate the explicit session ID.
            sessionId: sessionId as String? ?? 'session-$learnerId',
            lessonId: id,
            revision: revision,
            answers: answers.cast<String, int>(),
          ),
          ack: receipt is String
              ? SubmissionAck(
                  receiptId: receipt,
                  score: serverScore as int? ?? 0,
                  total: serverTotal as int? ?? answers.length,
                )
              : null,
          rejection: blocked,
          status: status,
          attemptCount: attemptCount,
          lastErrorCode: lastErrorCode as String?,
          createdAt: createdAt is String
              ? DateTime.parse(createdAt)
              : DateTime.fromMillisecondsSinceEpoch(0),
          updatedAt: updatedAt is String
              ? DateTime.parse(updatedAt)
              : DateTime.fromMillisecondsSinceEpoch(0),
          // Older pending entries may already have been sent before an upgrade.
          delivery: delivery ?? SubmissionDelivery.uncertain,
        ),
      );
    });
  }

  Future<void> write(String learnerId, Map<String, OutboxItem> entries) =>
      _storage.write(
        _key(learnerId),
        jsonEncode({
          for (final entry in entries.entries)
            entry.key: {
              'operationKey': entry.value.snapshot.operationKey,
              'learnerId': entry.value.snapshot.learnerId,
              'sessionId': entry.value.snapshot.sessionId,
              'lessonId': entry.value.snapshot.lessonId,
              'revision': entry.value.snapshot.revision,
              'answers': entry.value.snapshot.answers,
              'delivery': entry.value.delivery.name,
              'status': entry.value.status.name,
              'attemptCount': entry.value.attemptCount,
              if (entry.value.lastErrorCode case final code?)
                'lastErrorCode': code,
              'createdAt': entry.value.createdAt.toIso8601String(),
              'updatedAt': entry.value.updatedAt.toIso8601String(),
              if (entry.value.ack case final ack?) 'receiptId': ack.receiptId,
              if (entry.value.ack case final ack?) 'serverScore': ack.score,
              if (entry.value.ack case final ack?) 'serverTotal': ack.total,
              if (entry.value.rejection case final rejection?)
                'rejection': rejection.name,
            },
        }),
      );

  Future<void> clear(String learnerId) => _storage.delete(_key(learnerId));
}
