import 'package:flutter/material.dart';

import '../../controllers/lesson_controller.dart';
import '../../domain/learner.dart';
import '../../domain/lesson.dart';
import '../../domain/submission.dart';

class LessonListScreen extends StatelessWidget {
  const LessonListScreen({
    super.key,
    required this.controller,
    this.learner,
    this.onSwitch,
    this.onSignOut,
    this.onBack,
  });

  final LessonController controller;
  final Learner? learner;
  final VoidCallback? onSwitch;
  final VoidCallback? onSignOut;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final learner = this.learner;
    final feed = controller.feed;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: onBack == null ? null : BackButton(onPressed: onBack),
        backgroundColor: colors.surfaceContainerLowest,
        titleSpacing: onBack == null ? 16 : 0,
        shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
        title: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Icon(
                  Icons.flight_takeoff,
                  color: colors.onPrimary,
                  size: 22,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Lessons',
                style: theme.textTheme.titleLarge,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (learner != null) _LearnerBadge(learner),
          if (onSwitch != null || onSignOut != null)
            PopupMenuButton<bool>(
              tooltip: 'Learner menu',
              position: PopupMenuPosition.under,
              color: colors.surfaceContainerLowest,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: colors.outlineVariant),
              ),
              onSelected: (switchLearner) {
                if (switchLearner) {
                  onSwitch?.call();
                } else {
                  onSignOut?.call();
                }
              },
              itemBuilder: (context) => [
                if (onSwitch != null)
                  const PopupMenuItem(
                    value: true,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.swap_horiz),
                      title: Text('Switch learner'),
                    ),
                  ),
                if (onSignOut != null)
                  PopupMenuItem(
                    value: false,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.logout, color: colors.error),
                      title: Text(
                        'Log out',
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (learner != null) ...[
                _ModePicker(controller),
                const SizedBox(height: 16),
              ],
              if (controller.loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Loading lessons',
                    ),
                  ),
                )
              else if (feed != null) ...[
                if (feed.offline) ...[
                  _OfflineNotice(remaining: controller.leaseRemaining),
                  const SizedBox(height: 16),
                ],
                if (feed.failed) ...[
                  _StudyMessage(
                    text: feed.lessons.isEmpty
                        ? 'Lessons could not be loaded.'
                        : 'Lessons could not be refreshed. Showing downloaded content.',
                    onRetry: () => controller.load(controller.mode),
                  ),
                  const SizedBox(height: 12),
                ],
                if (controller.progressError case final error?)
                  _StudyMessage(text: error, onRetry: controller.retryProgress),
                if (feed.lessons.isEmpty && !feed.failed)
                  _StudyMessage(
                    text: feed.offline
                        ? 'No downloaded lessons yet.'
                        : 'No lessons are available.',
                    onRetry: () => controller.load(controller.mode),
                  ),
                for (final lesson in feed.lessons) ...[
                  _LessonCard(
                    lesson: lesson,
                    draft: controller.draftFor(lesson.id),
                    submission: controller.submissionFor(lesson.id),
                    cached: feed.cached,
                    showProgress: controller.canStudy,
                    onTap: () =>
                        controller.openLesson(lesson.id, lesson.revision),
                  ),
                  const SizedBox(height: 16),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LearnerBadge extends StatelessWidget {
  const _LearnerBadge(this.learner);

  final Learner learner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final initials = learner.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((word) => word.characters.firstOrNull?.toUpperCase() ?? '')
        .join();
    return Container(
      constraints: const BoxConstraints(maxWidth: 132),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: CircleAvatar(
              radius: 12,
              foregroundColor: colors.onPrimary,
              backgroundColor: colors.primary,
              child: Text(initials, style: const TextStyle(fontSize: 10)),
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              learner.name,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModePicker extends StatelessWidget {
  const _ModePicker(this.controller);

  final LessonController controller;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Demo lesson states',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final modes in const [
                [
                  (LessonMode.offline, 'Offline cached'),
                  (LessonMode.online, 'Online'),
                ],
                [(LessonMode.empty, 'Empty'), (LessonMode.error, 'Error')],
              ])
                Wrap(
                  spacing: 4,
                  children: [
                    for (final (mode, label) in modes)
                      ChoiceChip(
                        showCheckmark: false,
                        selected: controller.mode == mode,
                        label: Text(label),
                        labelStyle: TextStyle(
                          color: controller.mode == mode
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                        side: BorderSide.none,
                        backgroundColor: Colors.transparent,
                        selectedColor: colors.surfaceContainerLowest,
                        onSelected: (selected) {
                          if (selected) controller.load(mode);
                        },
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfflineNotice extends StatelessWidget {
  const _OfflineNotice({required this.remaining});

  final Duration? remaining;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final lease = remaining;
    final minutes = lease == null
        ? 0
        : (lease.inSeconds.clamp(0, 86400) / 60).ceil();
    final message = lease == null
        ? 'Sign in to access private progress.'
        : 'Private progress access valid for ${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m.';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFD9E7FC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cloud_off_outlined, color: colors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Offline — showing downloaded content.\n$message',
              style: TextStyle(color: colors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.lesson,
    required this.draft,
    required this.submission,
    required this.cached,
    required this.showProgress,
    required this.onTap,
  });

  final Lesson lesson;
  final LessonDraft? draft;
  final OutboxItem? submission;
  final bool cached;
  final bool showProgress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = draft?.answers.length ?? 0;
    final questionCount = lesson.questions.length;
    return Material(
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    lesson.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (cached)
                    _Badge(
                      'Cached',
                      Icons.download_done,
                      colors.surfaceContainerHigh,
                      colors.onSurface,
                    ),
                  if (count > 0 || submission != null)
                    _Badge(
                      submission?.ack != null
                          ? 'Submitted'
                          : submission?.pending == true
                          ? 'Pending submission'
                          : submission?.rejection != null
                          ? 'Needs attention'
                          : 'Unsynced answers',
                      submission?.ack != null
                          ? Icons.check_circle_outline
                          : Icons.save_outlined,
                      submission?.ack != null
                          ? colors.secondaryContainer
                          : const Color(0xFFFFEEC0),
                      submission?.ack != null
                          ? colors.onSecondaryContainer
                          : const Color(0xFF75410B),
                    ),
                ],
              ),
              if (draft != null && lesson.revision > draft!.lesson.revision)
                const Text('New revision available'),
              const SizedBox(height: 8),
              Text(
                lesson.description,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              Divider(color: colors.outlineVariant, height: 18),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      '$questionCount questions',
                      style: theme.textTheme.labelMedium,
                    ),
                    if (showProgress)
                      Text(
                        count == 0
                            ? 'Not started'
                            : '$count of $questionCount answered',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: count == 0
                              ? colors.onSurfaceVariant
                              : colors.secondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.icon, this.background, this.foreground);

  final String text;
  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 4),
          Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: foreground),
          ),
        ],
      ),
    ),
  );
}

class _StudyMessage extends StatelessWidget {
  const _StudyMessage({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}
