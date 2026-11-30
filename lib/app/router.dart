import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../controllers/lesson_controller.dart';
import '../controllers/session_controller.dart';
import '../domain/learner.dart';
import '../domain/lesson.dart';
import '../ui/screens/learner_picker_screen.dart';
import '../ui/screens/lesson_detail_screen.dart';
import '../ui/screens/lesson_list_screen.dart';
import '../ui/screens/lesson_quiz_screen.dart';
import '../ui/screens/lesson_review_screen.dart';
import '../ui/screens/login_screen.dart';

class _UnsyncedAnswersDialog extends StatelessWidget {
  const _UnsyncedAnswersDialog({
    required this.count,
    required this.switchLearner,
    required this.onSync,
    required this.onSwitchAnyway,
    required this.onCancel,
  });

  final int count;
  final bool switchLearner;
  final VoidCallback onSync;
  final VoidCallback onSwitchAnyway;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final noun = count == 1 ? 'answer' : 'answers';
    final action = switchLearner ? 'Switching learner' : 'Signing out';
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: colors.tertiary),
                const SizedBox(width: 10),
                Text(
                  'Unsynced answers',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'You have $count unsynced $noun. $action will remove this learner’s data from this device.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: onSync, child: const Text('Sync first')),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onSwitchAnyway,
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.error,
                side: BorderSide(color: colors.error),
              ),
              child: Text(switchLearner ? 'Switch anyway' : 'Sign out anyway'),
            ),
            TextButton(onPressed: onCancel, child: const Text('Cancel')),
          ],
        ),
      ),
    );
  }
}

class _SessionExpiredDialog extends StatelessWidget {
  const _SessionExpiredDialog({
    required this.hasPendingSubmission,
    required this.onSignIn,
    required this.onBack,
  });

  final bool hasPendingSubmission;
  final Future<void> Function() onSignIn;
  final Future<void> Function() onBack;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.tertiaryContainer,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Icon(
                  Icons.lock_outline,
                  size: 32,
                  color: colors.onTertiaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Session expired',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Sign in again to continue. Your saved answers are kept on this device.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (hasPendingSubmission) ...[
              const SizedBox(height: 12),
              Text(
                'Submission pending: saved answers still need server confirmation. Sign in again to sync them.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.visibility_off_outlined, color: colors.error),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Private lesson progress is hidden while locked',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async => onSignIn(),
                icon: const Icon(Icons.login),
                label: const Text('Sign in again'),
              ),
            ),
            TextButton.icon(
              onPressed: () async => onBack(),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back to lessons'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionExpiredOverlay extends StatefulWidget {
  const _SessionExpiredOverlay({
    required this.hasPendingSubmission,
    required this.onSignIn,
    required this.onBack,
  });

  final bool hasPendingSubmission;
  final Future<void> Function() onSignIn;
  final Future<void> Function() onBack;

  @override
  State<_SessionExpiredOverlay> createState() => _SessionExpiredOverlayState();
}

class _SessionExpiredOverlayState extends State<_SessionExpiredOverlay> {
  bool _allowPop = false;

  Future<void> _signInAgain() async {
    await widget.onSignIn();
    await _close();
  }

  Future<void> _backToLessons() async {
    await widget.onBack();
    await _close();
  }

  Future<void> _close() async {
    if (!mounted) return;
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _allowPop,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: const ColoredBox(color: Colors.black45),
          ),
        ),
        Center(
          child: _SessionExpiredDialog(
            hasPendingSubmission: widget.hasPendingSubmission,
            onSignIn: _signInAgain,
            onBack: _backToLessons,
          ),
        ),
      ],
    ),
  );
}

class SessionGate extends StatefulWidget {
  const SessionGate({
    super.key,
    required this.createController,
    this.createLessons,
    required this.demoLearners,
    this.mockServerControlsBuilder,
  });

  final SessionController Function() createController;
  final LessonController Function()? createLessons;
  final List<Learner> demoLearners;
  final WidgetBuilder? mockServerControlsBuilder;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

enum _UnsyncedExitChoice { sync, switchAnyway, cancel }

class _SessionGateState extends State<SessionGate> {
  late final SessionController _controller;
  late final LessonController? _lessons;
  late final Listenable _updates;
  late final AppLifecycleListener _lifecycle;
  bool _restoring = true;
  bool _confirmingLearner = false;
  bool _viewingDownloads = false;
  bool _viewingExpiredLessons = false;
  bool _leavingSession = false;
  bool _cleanupFailed = false;
  bool _expiryDialogShown = false;
  String? _pendingDraftCleanup;
  Learner? _pendingLearnerSwitch;

  @override
  void initState() {
    super.initState();
    _controller = widget.createController();
    _lessons = widget.createLessons?.call();
    _updates = Listenable.merge([_controller, _lessons]);
    _controller.addListener(_syncLessonSession);
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _controller.onResume();
        _lessons?.refreshLeaseCountdown();
        _lessons?.resumePendingSubmission();
      },
    );
    _restore();
  }

  Future<void> _restore() async {
    await _controller.restore();
    if (mounted && _controller.session == null) {
      await _lessons?.load(LessonMode.offline);
    }
    if (mounted) setState(() => _restoring = false);
  }

  void _syncLessonSession() {
    final lessons = _lessons;
    if (lessons == null) return;
    if (_controller.expiredLearnerId != null) {
      if (lessons.quizOpen) {
        lessons.lockPrivateAccess();
      } else {
        lessons.setSession(null);
      }
      return;
    }
    lessons.setSession(_confirmingLearner ? null : _controller.session);
  }

  void _showExpiryDialogIfNeeded({bool force = false}) {
    if (_expiryDialogShown ||
        _controller.expiredLearnerId == null ||
        (!force && _lessons?.quizOpen != true)) {
      return;
    }
    _expiryDialogShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final learnerId = _controller.expiredLearnerId;
      final hasPendingSubmission =
          _lessons?.hadPendingSubmissionAtSessionEnd == true ||
          (learnerId != null &&
              await _lessons?.hasPendingSubmissionFor(learnerId) == true);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        builder: (_) => _SessionExpiredOverlay(
          hasPendingSubmission: hasPendingSubmission,
          onSignIn: _signInAgain,
          onBack: _backToLessons,
        ),
      );
      if (mounted) {
        _expiryDialogShown = false;
        _controller.clearError();
      }
    });
  }

  Future<void> _backToLessons() async {
    await _controller.signOut();
    final lessons = _lessons;
    if (lessons != null) {
      lessons.closeQuiz();
      lessons.setSession(null);
      await lessons.load(LessonMode.offline);
    }
    if (mounted) {
      setState(() {
        _viewingDownloads = false;
        _viewingExpiredLessons = true;
      });
    }
  }

  Future<void> _signInAgain() async {
    await _controller.signOut();
    if (!mounted) return;
    setState(() {
      _viewingDownloads = false;
      _viewingExpiredLessons = false;
    });
  }

  Future<bool> _signIn(String email, String password) async {
    if (_controller.busy) return false;
    _confirmingLearner = true;
    final signedIn = await _controller.signIn(email, password);
    if (mounted) {
      setState(() {
        _confirmingLearner = signedIn;
        if (signedIn) _expiryDialogShown = false;
      });
    }
    return signedIn;
  }

  void _continueAsVerifiedLearner(Learner learner) {
    if (_controller.busy) return;
    if (_controller.session?.learner.id != learner.id) {
      _confirmSignOut(switchLearner: true, nextLearner: learner);
      return;
    }
    setState(() => _confirmingLearner = false);
    _syncLessonSession();
  }

  void _viewDownloads() {
    _lessons?.load(LessonMode.offline);
    setState(() => _viewingDownloads = true);
  }

  Future<void> _confirmSignOut({
    required bool switchLearner,
    Learner? nextLearner,
  }) async {
    final learnerId = _controller.session?.learner.id;
    if (learnerId == null) return;
    final lessons = _lessons;
    var confirmed = false;
    if (lessons != null && lessons.unsyncedAnswerCount > 0) {
      while (mounted && !confirmed) {
        final choice = await showDialog<_UnsyncedExitChoice>(
          context: context,
          barrierDismissible: false,
          builder: (context) => _UnsyncedAnswersDialog(
            count: lessons.unsyncedAnswerCount,
            switchLearner: switchLearner,
            onSync: () => Navigator.of(context).pop(_UnsyncedExitChoice.sync),
            onSwitchAnyway: () =>
                Navigator.of(context).pop(_UnsyncedExitChoice.switchAnyway),
            onCancel: () =>
                Navigator.of(context).pop(_UnsyncedExitChoice.cancel),
          ),
        );
        if (!mounted ||
            choice == null ||
            choice == _UnsyncedExitChoice.cancel) {
          return;
        }
        if (choice == _UnsyncedExitChoice.switchAnyway) {
          confirmed = true;
          break;
        }

        final synced = await lessons.syncOnePendingSubmission();
        if (!mounted) return;
        if (lessons.unsyncedAnswerCount == 0) {
          confirmed = true;
          break;
        }
        final message = lessons.feed?.offline == true
            ? 'Connect to the internet before syncing your answers.'
            : synced
            ? 'Some answers are still unsynced. Sync again or switch anyway.'
            : 'Draft answers must be submitted from the quiz before they can be synced.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } else {
      final title = switchLearner ? 'Switch learner?' : 'Sign out?';
      confirmed =
          await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(title),
              content: const Text(
                'This clears the current learner’s session and private data from this device.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(switchLearner ? 'Switch' : 'Sign out'),
                ),
              ],
            ),
          ) ??
          false;
    }
    if (!mounted || confirmed != true || _leavingSession) return;
    final activeId = _controller.session?.learner.id;
    if (activeId != null && activeId != learnerId) return;

    _pendingDraftCleanup = learnerId;
    _pendingLearnerSwitch = nextLearner;
    await _finishSignOut();
  }

  Future<void> _finishSignOut() async {
    if (_leavingSession) return;
    setState(() => _leavingSession = true);
    final learnerId = _pendingDraftCleanup;
    final nextLearner = _pendingLearnerSwitch;
    final lessons = _lessons;
    final results = await Future.wait([
      if (learnerId != null && lessons != null)
        lessons.clearForSignOut(learnerId),
      _controller.signOut(),
    ]);
    if (!mounted) return;

    final cleared = results.every((result) => result);
    setState(() {
      _leavingSession = false;
      _cleanupFailed = !cleared;
      _confirmingLearner = false;
      if (cleared) {
        _pendingDraftCleanup = null;
        _pendingLearnerSwitch = null;
      }
    });
    if (!cleared || nextLearner == null) return;

    setState(() => _confirmingLearner = true);
    _syncLessonSession();
    await _controller.signInDemo(nextLearner.id);
    if (!mounted) return;
    setState(() => _confirmingLearner = false);
    _syncLessonSession();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _updates,
      builder: (context, _) {
        if (_restoring || _leavingSession) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Restoring session',
              ),
            ),
          );
        }

        _showExpiryDialogIfNeeded();

        if (_cleanupFailed) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'The previous learner’s data could not be cleared.',
                    ),
                    TextButton(
                      onPressed: _finishSignOut,
                      child: const Text('Retry sign-out'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final session = _controller.session;
        final lessons = _lessons;
        if (session != null && _confirmingLearner) {
          final learner = session.learner;
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && !_controller.busy) {
                _confirmSignOut(switchLearner: false);
              }
            },
            child: LearnerPickerScreen(
              key: ValueKey('confirm-${learner.id}'),
              learners: [
                for (final demo in widget.demoLearners)
                  demo.id == learner.id ? learner : demo,
                if (!widget.demoLearners.any((demo) => demo.id == learner.id))
                  learner,
              ],
              verifiedLearner: learner,
              onContinue: _continueAsVerifiedLearner,
              onBack: _controller.busy
                  ? null
                  : () => _confirmSignOut(switchLearner: false),
              busy: _controller.busy,
            ),
          );
        }
        if (lessons != null &&
            (session != null || _viewingDownloads || _viewingExpiredLessons)) {
          if (lessons.reviewOpen) {
            return LessonReviewScreen(controller: lessons);
          }
          if (lessons.quizOpen) {
            return LessonQuizScreen(controller: lessons);
          }
          if (lessons.openedLesson != null) {
            return LessonDetailScreen(
              controller: lessons,
              sessionExpired: _controller.expiredLearnerId != null,
              onSessionExpiredQuiz: () =>
                  _showExpiryDialogIfNeeded(force: true),
            );
          }
          return LessonListScreen(
            controller: lessons,
            learner: session?.learner,
            onBack: session == null && !_viewingExpiredLessons
                ? () => setState(() => _viewingDownloads = false)
                : null,
            onSwitch:
                session != null &&
                    widget.demoLearners.isNotEmpty &&
                    !_controller.busy
                ? () => _confirmSignOut(switchLearner: true)
                : null,
            onSignOut: session != null && !_controller.busy
                ? () => _confirmSignOut(switchLearner: false)
                : null,
            mockServerControlsBuilder: widget.mockServerControlsBuilder,
          );
        }
        if (session != null) {
          final learner = session.learner;
          return LearnerPickerScreen(
            key: ValueKey(learner.id),
            learners: widget.demoLearners,
            activeLearner: learner,
            isOffline: session.isOffline,
            onSwitch: widget.demoLearners.isEmpty || _controller.busy
                ? null
                : () => _confirmSignOut(switchLearner: true),
            onSignOut: _controller.busy
                ? null
                : () => _confirmSignOut(switchLearner: false),
          );
        }

        return LoginScreen(
          onViewDownloads: (lessons?.feed?.lessons.isNotEmpty ?? false)
              ? _viewDownloads
              : null,
          onSignIn: _signIn,
          onClearError: _controller.clearError,
          error: _controller.error,
          busy: _controller.busy,
        );
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.removeListener(_syncLessonSession);
    _controller.dispose();
    _lessons?.dispose();
    super.dispose();
  }
}
