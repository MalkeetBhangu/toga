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

class SessionGate extends StatefulWidget {
  const SessionGate({
    super.key,
    required this.createController,
    this.createLessons,
    required this.demoLearners,
  });

  final SessionController Function() createController;
  final LessonController Function()? createLessons;
  final List<Learner> demoLearners;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late final SessionController _controller;
  late final LessonController? _lessons;
  late final Listenable _updates;
  late final AppLifecycleListener _lifecycle;
  bool _restoring = true;
  bool _choosingLearner = false;
  bool _confirmingLearner = false;
  bool _viewingDownloads = false;
  bool _leavingSession = false;
  bool _cleanupFailed = false;
  String? _pendingDraftCleanup;
  bool _switchAfterCleanup = false;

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
    _lessons?.setSession(_confirmingLearner ? null : _controller.session);
  }

  Future<bool> _signIn(String email, String password) async {
    if (_controller.busy) return false;
    _confirmingLearner = true;
    final signedIn = await _controller.signIn(email, password);
    if (mounted && !signedIn) setState(() => _confirmingLearner = false);
    return signedIn;
  }

  void _continueAsVerifiedLearner(Learner learner) {
    if (_controller.busy || _controller.session?.learner.id != learner.id) {
      return;
    }
    setState(() => _confirmingLearner = false);
    _syncLessonSession();
  }

  void _viewDownloads() {
    _lessons?.load(LessonMode.offline);
    setState(() => _viewingDownloads = true);
  }

  void _chooseLearner() {
    _controller.clearError();
    setState(() {
      _confirmingLearner = false;
      _choosingLearner = true;
    });
  }

  void _backToLogin() {
    if (_controller.busy) return;
    _controller.clearError();
    setState(() => _choosingLearner = false);
  }

  Future<void> _signInDemo(Learner learner) async {
    final signedIn = await _controller.signInDemo(learner.id);
    if (mounted && signedIn) setState(() => _choosingLearner = false);
  }

  Future<void> _confirmSignOut({required bool switchLearner}) async {
    final learnerId = _controller.session?.learner.id;
    if (learnerId == null) return;
    final title = switchLearner ? 'Switch learner?' : 'Sign out?';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: const Text(
          'This clears the current learner’s session on this device. Any unsynced work for this learner would be lost.',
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
    );
    if (!mounted || confirmed != true || _leavingSession) return;
    final activeId = _controller.session?.learner.id;
    if (activeId != null && activeId != learnerId) return;

    _pendingDraftCleanup = learnerId;
    _switchAfterCleanup = switchLearner;
    await _finishSignOut();
  }

  Future<void> _finishSignOut() async {
    if (_leavingSession) return;
    setState(() => _leavingSession = true);
    final learnerId = _pendingDraftCleanup;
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
      if (cleared) _pendingDraftCleanup = null;
    });
    if (cleared && _switchAfterCleanup) _chooseLearner();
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
              key: ValueKey(learner.id),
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
        if (lessons != null && (session != null || _viewingDownloads)) {
          if (lessons.reviewOpen) {
            return LessonReviewScreen(controller: lessons);
          }
          if (lessons.quizOpen) {
            return LessonQuizScreen(controller: lessons);
          }
          if (lessons.openedLesson != null) {
            return LessonDetailScreen(controller: lessons);
          }
          return LessonListScreen(
            controller: lessons,
            learner: session?.learner,
            onBack: session == null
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

        if (_choosingLearner) {
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _backToLogin();
            },
            child: LearnerPickerScreen(
              learners: widget.demoLearners,
              onContinue: _signInDemo,
              onBack: _controller.busy ? null : _backToLogin,
              error: _controller.error,
              busy: _controller.busy,
            ),
          );
        }

        return LoginScreen(
          onChooseLearner: widget.demoLearners.isEmpty ? null : _chooseLearner,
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
