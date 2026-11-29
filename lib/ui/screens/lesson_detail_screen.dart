import 'package:flutter/material.dart';

import '../../controllers/lesson_controller.dart';
import '../../domain/lesson.dart';

class LessonDetailScreen extends StatelessWidget {
  const LessonDetailScreen({super.key, required this.controller});

  final LessonController controller;

  @override
  Widget build(BuildContext context) {
    final lesson = controller.openedLesson!;
    final draft = controller.draftFor(lesson.id);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) controller.closeLesson();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: colors.surfaceContainerLowest,
          shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
          leading: BackButton(onPressed: controller.closeLesson),
          titleSpacing: 0,
          title: const Text('Lesson detail'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    if (controller.feed?.cached == true)
                      const _DetailBadge(
                        'Cached - readable offline',
                        icon: Icons.download_done,
                      ),
                    _DetailBadge('Revision ${lesson.revision}'),
                  ],
                ),
                const SizedBox(height: 10),
                Semantics(
                  header: true,
                  child: Text(
                    lesson.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (controller.leaseRemaining == null) ...[
                  const SizedBox(height: 8),
                  const Text('Read-only lesson. Sign in to save answers.'),
                ],
                if (lesson.figure == LessonFigure.airfoil) ...[
                  const SizedBox(height: 16),
                  const _AirfoilFigure(),
                ],
                const SizedBox(height: 16),
                if (lesson.sections.isEmpty)
                  Text(lesson.description, style: theme.textTheme.bodyLarge),
                for (final (index, section) in lesson.sections.indexed) ...[
                  Semantics(
                    header: true,
                    child: Text(
                      '${index + 1}. ${section.title}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(section.body, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 16),
                ],
                if (draft != null && draft.lesson.revision != lesson.revision)
                  Text(
                    'Your saved quiz uses revision ${draft.lesson.revision}.',
                  ),
                if (controller.progressError case final error?) ...[
                  Text(error, style: TextStyle(color: colors.error)),
                  TextButton(
                    onPressed: controller.retryProgress,
                    child: const Text('Retry'),
                  ),
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: controller.leaseRemaining == null
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  border: Border(top: BorderSide(color: colors.outlineVariant)),
                ),
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.all(16),
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 608),
                      child: FilledButton.icon(
                        onPressed: controller.canStudy
                            ? controller.startQuiz
                            : null,
                        icon: const Icon(Icons.play_arrow_outlined, size: 19),
                        label: Text(
                          controller.openedSubmission != null
                              ? 'View submission'
                              : draft == null
                              ? 'Start quiz'
                              : 'Resume quiz',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _DetailBadge extends StatelessWidget {
  const _DetailBadge(this.label, {this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon case final badgeIcon?) ...[
              Icon(badgeIcon, size: 14),
              const SizedBox(width: 5),
            ],
            Flexible(child: Text(label, style: theme.textTheme.labelMedium)),
          ],
        ),
      ),
    );
  }
}

class _AirfoilFigure extends StatelessWidget {
  const _AirfoilFigure();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 192),
            child: AspectRatio(
              aspectRatio: 2.1,
              child: CustomPaint(
                painter: _AirfoilPainter(
                  colors.primary,
                  colors.primaryContainer,
                  colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Fig 1.1 — Relative airflow, chord line, and aerodynamic force vectors.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AirfoilPainter extends CustomPainter {
  const _AirfoilPainter(this.accent, this.fill, this.outline);

  final Color accent;
  final Color fill;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    Offset point(double x, double y) => Offset(size.width * x, size.height * y);
    final leading = point(.22, .43);
    final trailing = point(.82, .68);
    final airfoil = Path()
      ..moveTo(leading.dx, leading.dy)
      ..cubicTo(
        size.width * .26,
        size.height * .12,
        size.width * .59,
        size.height * .42,
        trailing.dx,
        trailing.dy,
      )
      ..quadraticBezierTo(
        size.width * .38,
        size.height * .66,
        leading.dx,
        leading.dy,
      )
      ..close();
    final line = Paint()
      ..color = outline
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(airfoil, Paint()..color = fill);
    canvas.drawPath(airfoil, line..style = PaintingStyle.stroke);
    line.style = PaintingStyle.fill;
    canvas.drawLine(leading, trailing, line);

    void arrow(Offset start, Offset end) {
      final segment = end - start;
      final direction = segment / segment.distance;
      final back = end - direction * 8;
      final side = Offset(-direction.dy, direction.dx) * 4;
      canvas.drawLine(start, end, line);
      canvas.drawLine(end, back + side, line);
      canvas.drawLine(end, back - side, line);
    }

    line.color = accent;
    arrow(point(.44, .49), point(.44, .12));
    arrow(point(.44, .49), point(.69, .49));
    arrow(point(.09, .83), point(.43, .83));
  }

  @override
  bool shouldRepaint(_AirfoilPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.fill != fill ||
      oldDelegate.outline != outline;
}
