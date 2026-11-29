import 'package:flutter/material.dart';

import '../../domain/learner.dart';
import '../widgets/sign_in_layout.dart';

class LearnerPickerScreen extends StatefulWidget {
  const LearnerPickerScreen({
    super.key,
    required this.learners,
    this.activeLearner,
    this.verifiedLearner,
    this.isOffline = false,
    this.onContinue,
    this.onSwitch,
    this.onSignOut,
    this.onBack,
    this.error,
    this.busy = false,
  });

  final List<Learner> learners;
  final Learner? activeLearner;
  final Learner? verifiedLearner;
  final bool isOffline;
  final ValueChanged<Learner>? onContinue;
  final VoidCallback? onSwitch;
  final VoidCallback? onSignOut;
  final VoidCallback? onBack;
  final String? error;
  final bool busy;

  @override
  State<LearnerPickerScreen> createState() => _LearnerPickerScreenState();
}

class _LearnerPickerScreenState extends State<LearnerPickerScreen> {
  Learner? _selectedLearner;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final verifiedLearner = widget.verifiedLearner;
    final selectedLearner =
        verifiedLearner ?? _selectedLearner ?? widget.learners.firstOrNull;
    final activeLearner = widget.activeLearner;
    final signedIn = activeLearner != null;
    final error = widget.error;

    return SignInLayout(
      top: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              Expanded(
                child: _VariantButton(
                  label: 'Choose learner',
                  selected: !signedIn,
                  onPressed: widget.onSwitch,
                ),
              ),
              Expanded(
                child: _VariantButton(
                  label: 'Signed-in variant',
                  selected: signedIn,
                  onPressed: null,
                ),
              ),
            ],
          ),
        ),
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SignInHeader(
            title: signedIn ? 'Signed in' : 'Choose learner',
            subtitle: signedIn && widget.isOffline ? 'Offline access' : null,
          ),
          const SizedBox(height: 24),
          if (signedIn) ...[
            _LearnerCard(
              learner: activeLearner,
              selected: true,
              demoAccount: widget.learners.any(
                (learner) => learner.id == activeLearner.id,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: widget.onSwitch,
              child: const Text('Switch learner'),
            ),
            TextButton(
              onPressed: widget.onSignOut,
              child: const Text('Sign out'),
            ),
          ] else ...[
            for (final learner in widget.learners)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _LearnerCard(
                  key: ValueKey(learner.id),
                  learner: learner,
                  selected: learner.id == selectedLearner?.id,
                  showRadio: verifiedLearner != null,
                  onPressed: widget.busy || verifiedLearner != null
                      ? null
                      : () => setState(() => _selectedLearner = learner),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: widget.busy || selectedLearner == null
                  ? null
                  : () => widget.onContinue?.call(selectedLearner),
              child: Text(widget.busy ? 'Signing in…' : 'Continue'),
            ),
            if (widget.onBack != null)
              TextButton(
                onPressed: widget.onBack,
                child: const Text('Back to sign in'),
              ),
          ],
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Text(error, style: TextStyle(color: colors.error)),
            ),
        ],
      ),
    );
  }
}

class _VariantButton extends StatelessWidget {
  const _VariantButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      selected: selected,
      child: TextButton(
        style: TextButton.styleFrom(
          backgroundColor: selected ? colors.surfaceContainerLowest : null,
          foregroundColor: selected ? colors.primary : colors.onSurfaceVariant,
          disabledForegroundColor: colors.onSurfaceVariant,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: theme.textTheme.labelMedium,
        ),
        onPressed: onPressed,
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

class _LearnerCard extends StatelessWidget {
  const _LearnerCard({
    super.key,
    required this.learner,
    required this.selected,
    this.demoAccount = true,
    this.showRadio = false,
    this.onPressed,
  });

  final Learner learner;
  final bool selected;
  final bool demoAccount;
  final bool showRadio;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final initials = learner.name
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    final canSelect = onPressed != null;
    final usesRadio = canSelect || showRadio;

    return Semantics(
      checked: usesRadio ? selected : null,
      enabled: usesRadio ? canSelect || selected : null,
      inMutuallyExclusiveGroup: usesRadio,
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
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 78),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: selected
                          ? colors.primary
                          : colors.surfaceContainerHighest,
                      foregroundColor: selected
                          ? colors.onPrimary
                          : colors.onSurface,
                      child: Text(initials),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          learner.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: selected
                                ? colors.onPrimaryContainer
                                : colors.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (demoAccount)
                          Text(
                            'Demo account',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    usesRadio
                        ? selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked
                        : Icons.check_circle_outline,
                    color: selected ? colors.primary : colors.onSurfaceVariant,
                    size: 22,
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
