import 'package:flutter/material.dart';

import '../../controllers/lesson_controller.dart';

class LessonQuizScreen extends StatefulWidget {
  const LessonQuizScreen({super.key, required this.controller});

  final LessonController controller;

  @override
  State<LessonQuizScreen> createState() => _LessonQuizScreenState();
}

class _LessonQuizScreenState extends State<LessonQuizScreen> {
  String? _restoreMessage;

  @override
  void initState() {
    super.initState();
    final controller = widget.controller;
    final draft = controller.draftFor(controller.openedLesson!.id);
    if (draft != null) {
      _restoreMessage =
          'Restored your progress (Revision ${draft.lesson.revision})\n'
          '— Question ${draft.position + 1} of ${draft.lesson.questions.length}';
    }
  }

  Future<void> _confirmRevision() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start the new revision?'),
        content: const Text('This replaces the saved answers for this lesson.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Start new revision'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await widget.controller.startNewRevision();
    if (mounted && widget.controller.newerRevision == null) _dismissRestore();
  }

  void _dismissRestore() => setState(() => _restoreMessage = null);

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final draft = controller.openedDraft!;
    final lesson = draft.lesson;
    final position = draft.position;
    final questionCount = lesson.questions.length;
    final question = lesson.questions[position];
    final error = controller.progressError;
    final enabled = controller.canStudy && !controller.saving;
    final hasSavedDraft = controller.draftFor(lesson.id) != null;
    final lastQuestion = position == questionCount - 1;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final restoreMessage = _restoreMessage;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) controller.closeQuiz();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _QuizHeader(
                position: position,
                questionCount: questionCount,
                offline: controller.feed?.offline ?? false,
                saving: controller.saving,
                hasSavedDraft: hasSavedDraft,
                saveFailed: error != null,
                onClose: controller.closeQuiz,
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: ListView(
                      key: ValueKey(question.id),
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                      children: [
                        if (restoreMessage != null) ...[
                          _RestoreNotice(
                            message: restoreMessage,
                            onDismiss: _dismissRestore,
                          ),
                          const SizedBox(height: 24),
                        ],
                        if (controller.newerRevision != null) ...[
                          Text(
                            'You’re continuing the saved quiz on revision ${lesson.revision}.',
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton(
                              onPressed: enabled ? _confirmRevision : null,
                              child: const Text('Start new revision'),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (error != null) ...[
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              error,
                              style: TextStyle(color: colors.error),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Semantics(
                          header: true,
                          child: Text(
                            question.prompt,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 20,
                              height: 1.35,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        for (final (index, option) in question.options.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _AnswerCard(
                              text: option.text,
                              selected: draft.answers[question.id] == index,
                              onTap: enabled
                                  ? () => controller.chooseAnswer(index)
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _QuizActions(
          onPrevious: enabled && position > 0
              ? () => controller.moveTo(position - 1)
              : null,
          onNext: !enabled
              ? null
              : lastQuestion || controller.editingReview
              ? controller.showReview
              : () => controller.moveTo(position + 1),
          nextLabel: controller.editingReview
              ? 'Back to review'
              : lastQuestion
              ? 'Review'
              : 'Next',
        ),
      ),
    );
  }
}

class _QuizHeader extends StatelessWidget {
  const _QuizHeader({
    required this.position,
    required this.questionCount,
    required this.offline,
    required this.saving,
    required this.hasSavedDraft,
    required this.saveFailed,
    required this.onClose,
  });

  final int position;
  final int questionCount;
  final bool offline;
  final bool saving;
  final bool hasSavedDraft;
  final bool saveFailed;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = saving
        ? 'Saving…'
        : saveFailed
        ? 'Could not save'
        : hasSavedDraft
        ? 'Saved on this device'
        : 'Progress saves on this device';
    final statusColor = saveFailed ? colors.error : colors.secondary;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Close quiz',
                        onPressed: onClose,
                        icon: const Icon(Icons.close, size: 22),
                      ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            'Question ${position + 1} of $questionCount',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (var step = 0; step < questionCount; step++)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                              end: step < questionCount - 1 ? 4 : 0,
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: step <= position
                                    ? colors.primary
                                    : colors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const SizedBox(height: 8),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      saveFailed
                          ? Icons.error_outline
                          : hasSavedDraft && !saving
                          ? Icons.check_circle_outline
                          : Icons.save_outlined,
                      size: 15,
                      color: statusColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: Text(
                        status,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: statusColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        offline ? 'Offline mode' : 'Online mode',
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RestoreNotice extends StatelessWidget {
  const _RestoreNotice({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.inverseSurface,
      elevation: 2,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 6),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onInverseSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            TextButton(
              onPressed: onDismiss,
              style: TextButton.styleFrom(
                foregroundColor: colors.inversePrimary,
              ),
              child: const Text('Dismiss'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      checked: selected,
      enabled: onTap != null,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected
            ? colors.primaryContainer
            : colors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 80),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 24,
                    color: selected ? colors.primary : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      text,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: selected
                            ? colors.onPrimaryContainer
                            : colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuizActions extends StatelessWidget {
  const _QuizActions({
    required this.onPrevious,
    required this.onNext,
    required this.nextLabel,
  });

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final String nextLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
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
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onPrevious,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      shape: const StadiumBorder(),
                      side: BorderSide(color: colors.outline),
                    ),
                    child: const Text('Previous', textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: onNext,
                    child: Text(nextLabel, textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
