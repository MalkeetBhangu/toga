import 'package:flutter/material.dart';

import '../../controllers/lesson_controller.dart';
import '../../domain/lesson.dart';
import '../../domain/submission.dart';

enum _ReviewPhase { ready, pending, sending, acknowledged, failed, reconcile }

class LessonReviewScreen extends StatelessWidget {
  const LessonReviewScreen({super.key, required this.controller});

  final LessonController controller;

  Future<void> _confirmReset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start the updated lesson?'),
        content: const Text('This replaces the saved answers for this lesson.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Start updated lesson'),
          ),
        ],
      ),
    );
    if (context.mounted && confirmed == true) {
      await controller.resetRejectedSubmission();
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = controller.openedDraft!;
    final lesson = draft.lesson;
    final submission = controller.openedSubmission;
    final answers = submission?.snapshot.answers ?? draft.answers;
    final colors = Theme.of(context).colorScheme;
    final progress = controller.reviewSubmissionProgress;
    final phase = switch (submission) {
      null => _ReviewPhase.ready,
      OutboxItem(ack: _?) => _ReviewPhase.acknowledged,
      OutboxItem(rejection: _?) => _ReviewPhase.failed,
      _ when progress?.reconciling == true => _ReviewPhase.reconcile,
      _ when progress != null => _ReviewPhase.sending,
      OutboxItem(delivery: SubmissionDelivery.busy)
          when !controller.submitting =>
        _ReviewPhase.failed,
      _ => _ReviewPhase.pending,
    };
    final canEdit =
        phase == _ReviewPhase.ready &&
        !controller.submitting &&
        !controller.saving;
    final offline = controller.feed?.offline == true;
    final footer = switch (phase) {
      _ReviewPhase.ready => (
        label: 'Submit',
        action: controller.canSubmit ? controller.submitReview : null,
      ),
      _ReviewPhase.pending ||
      _ReviewPhase.sending => (label: 'Submit', action: null),
      _ReviewPhase.acknowledged => (
        label: 'Back to lessons',
        action: controller.closeLesson,
      ),
      _ => null,
    };
    final recoveryLabel = controller.replacementForRejectedSubmission == null
        ? 'Check for updated lesson'
        : 'Review updated lesson';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) controller.backFromReview();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: controller.backFromReview),
          titleSpacing: 0,
          title: Text(
            'Review',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          backgroundColor: colors.surfaceContainerLowest,
          shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
          actions: [
            if (phase != _ReviewPhase.ready || answers.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 176),
                  child: _ReviewBadge(phase: phase),
                ),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (submission != null) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Submitted answers are locked',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _ReviewPanel(
                    phase: phase,
                    submission: submission,
                    progress: progress,
                    offline: offline,
                    score: controller.reviewLocalScore,
                    retry: controller.canSubmit && phase != _ReviewPhase.ready
                        ? controller.submitReview
                        : null,
                    recoveryLabel: recoveryLabel,
                    onRecover: () {
                      if (controller.replacementForRejectedSubmission == null) {
                        controller.load(LessonMode.online);
                      } else {
                        _confirmReset(context);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                ] else if (answers.length < lesson.questions.length) ...[
                  Text(
                    'Answer all ${lesson.questions.length} questions before submitting.',
                  ),
                  const SizedBox(height: 12),
                ],
                if (controller.submissionError case final error?) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(error, style: TextStyle(color: colors.error)),
                  ),
                  const SizedBox(height: 12),
                ],
                for (final (index, question) in lesson.questions.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ReviewAnswer(
                      number: index + 1,
                      answer: switch (answers[question.id]) {
                        final int option
                            when option >= 0 &&
                                option < question.options.length =>
                          question.options[option],
                        _ => 'Unanswered',
                      },
                      onEdit: canEdit
                          ? () => controller.editAnswer(index)
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: footer == null
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  border: Border(top: BorderSide(color: colors.outlineVariant)),
                ),
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 608),
                      child: FilledButton(
                        onPressed: footer.action,
                        child: Text(footer.label),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _ReviewPanel extends StatelessWidget {
  const _ReviewPanel({
    required this.phase,
    required this.submission,
    required this.progress,
    required this.offline,
    required this.score,
    required this.retry,
    required this.recoveryLabel,
    required this.onRecover,
  });

  final _ReviewPhase phase;
  final OutboxItem submission;
  final SubmissionProgress? progress;
  final bool offline;
  final LocalQuizScore? score;
  final VoidCallback? retry;
  final String recoveryLabel;
  final VoidCallback onRecover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (background, foreground, icon) = _palette(phase);
    final localScore = score;
    final acknowledgedScore = submission.ack;
    final rejection = submission.rejection;
    final (heading, detail) = switch (phase) {
      _ReviewPhase.sending => (
        'Sending - attempt ${progress!.attempt} of 3',
        null,
      ),
      _ReviewPhase.reconcile => (
        'Checking whether your earlier submission was received…',
        'Your saved answers remain locked while we verify with the server.',
      ),
      _ReviewPhase.acknowledged => ('Server received your submission', null),
      _ReviewPhase.failed => switch (rejection) {
        SubmissionRejection.staleContent => (
          'This quiz revision is out of date',
          'Your answers are still saved.',
        ),
        SubmissionRejection.invalidAnswers => (
          'The service rejected these answers',
          'Your answers are still saved.',
        ),
        SubmissionRejection.permissionDenied => (
          'The service denied this submission',
          'Your answers are still saved.',
        ),
        null => (
          'Server busy, try again',
          'Your answers are safe and will not be lost.',
        ),
      },
      _ when submission.delivery == SubmissionDelivery.uncertain && !offline =>
        (null, 'Saved safely. The server has yet to confirm receipt.'),
      _ => (null, 'Saved safely. Will send when a connection is available'),
    };
    final active =
        phase == _ReviewPhase.sending || phase == _ReviewPhase.reconcile;

    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (active)
                    SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        color: foreground,
                        strokeWidth: 2,
                      ),
                    )
                  else
                    Icon(icon, size: 20, color: foreground),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (heading != null)
                          Text(
                            heading,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (detail != null) ...[
                          if (heading != null) const SizedBox(height: 4),
                          Text(detail, style: TextStyle(color: foreground)),
                        ],
                        if (phase == _ReviewPhase.acknowledged) ...[
                          const SizedBox(height: 4),
                          if (acknowledgedScore != null) ...[
                            Text(
                              'Server score: ${acknowledgedScore.score} / ${acknowledgedScore.total}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: foreground,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (localScore != null &&
                                (localScore.correct !=
                                        acknowledgedScore.score ||
                                    localScore.total !=
                                        acknowledgedScore.total))
                              Text(
                                'Device estimate differed from the server result.',
                                style: TextStyle(color: foreground),
                              ),
                          ] else
                            Text(
                              'Local score unavailable for this revision.',
                              style: TextStyle(color: foreground),
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (phase == _ReviewPhase.acknowledged) ...[
                Divider(color: foreground),
                Text(
                  'Submitted answers cannot be changed.',
                  style: TextStyle(color: foreground),
                ),
              ],
              if (phase == _ReviewPhase.failed && rejection == null) ...[
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: retry,
                  style: FilledButton.styleFrom(
                    backgroundColor: foreground,
                    minimumSize: const Size(104, 48),
                  ),
                  icon: const Icon(Icons.refresh, size: 17),
                  label: const Text('Retry'),
                ),
              ],
              if (phase == _ReviewPhase.failed &&
                  rejection == SubmissionRejection.staleContent)
                TextButton(onPressed: onRecover, child: Text(recoveryLabel)),
              if (phase == _ReviewPhase.pending && !offline && retry != null)
                TextButton(onPressed: retry, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewAnswer extends StatelessWidget {
  const _ReviewAnswer({
    required this.number,
    required this.answer,
    this.onEdit,
  });

  final int number;
  final String answer;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Question $number', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Text(answer, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            if (onEdit != null)
              Semantics(
                label: 'Edit answer to question $number',
                child: TextButton(onPressed: onEdit, child: const Text('Edit')),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewBadge extends StatelessWidget {
  const _ReviewBadge({required this.phase});

  final _ReviewPhase phase;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, icon) = _palette(
      phase == _ReviewPhase.reconcile ? _ReviewPhase.pending : phase,
    );
    final label = switch (phase) {
      _ReviewPhase.ready => 'Unsynced answers',
      _ReviewPhase.acknowledged => 'Acknowledged',
      _ReviewPhase.failed => 'Failed',
      _ => 'Pending submission',
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

(Color, Color, IconData) _palette(_ReviewPhase phase) => switch (phase) {
  _ReviewPhase.ready => (
    const Color(0xFFFFF0C2),
    const Color(0xFF75410B),
    Icons.save_outlined,
  ),
  _ReviewPhase.pending || _ReviewPhase.sending => (
    const Color(0xFFDAE7FC),
    const Color(0xFF1F3B91),
    Icons.schedule_outlined,
  ),
  _ReviewPhase.acknowledged => (
    const Color(0xFFD7FBE6),
    const Color(0xFF155438),
    Icons.check_circle_outline,
  ),
  _ReviewPhase.failed => (
    const Color(0xFFFFDAD6),
    const Color(0xFFAD1616),
    Icons.error_outline,
  ),
  _ReviewPhase.reconcile => (
    const Color(0xFFFFF1C6),
    const Color(0xFF7A3713),
    Icons.schedule_outlined,
  ),
};
