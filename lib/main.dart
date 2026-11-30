import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'controllers/lesson_controller.dart';
import 'controllers/session_controller.dart';
import 'core/clock.dart';
import 'data/local/lesson_store.dart';
import 'data/local/outbox_store.dart';
import 'data/remote/api_client.dart';
import 'data/remote/lesson_api.dart';
import 'data/remote/submission_api.dart';
import 'data/secure/platform_credential_storage.dart';
import 'data/secure/encrypted_private_storage.dart';
import 'data/secure/token_store.dart';
import 'dev/mock/mock_auth_server.dart';
import 'dev/mock/mock_clock.dart';
import 'dev/mock/mock_learners.dart';
import 'dev/mock/mock_lessons.dart';
import 'dev/mock/mock_server_controls.dart';
import 'dev/mock/mock_server_controls_sheet.dart';
import 'dev/mock/mock_submissions.dart';
import 'domain/lesson.dart';
import 'repositories/auth_repository.dart';
import 'repositories/lesson_repository.dart';
import 'repositories/submission_repository.dart';

Future<void> main() async {
  if (kDebugMode) {
    WidgetsFlutterBinding.ensureInitialized();
    final controls = MockServerControls(
      storage: PlatformCredentialStorage(namespace: 'toga.mock.controls'),
    );
    await controls.restore();
    runApp(createMockApp(mockServerControls: controls));
  } else {
    runApp(const TogaApp());
  }
}

Widget createMockApp({
  SecureCredentialStorage? clientStorage,
  SecureCredentialStorage? serverStorage,
  SecureCredentialStorage? studyStorage,
  SubmissionTransport? submissionTransport,
  MockServerControls? mockServerControls,
  Clock clock = const SystemClock(),
  bool offline = const bool.fromEnvironment('TOGA_MOCK_OFFLINE'),
  int unitsRevision = const int.fromEnvironment(
    'TOGA_MOCK_UNITS_REVISION',
    defaultValue: 1,
  ),
}) {
  final controls = mockServerControls ?? MockServerControls();
  final appClock = MockClock(clock, controls);
  final mockServerStorage =
      serverStorage ?? PlatformCredentialStorage(namespace: 'toga.mock.server');
  final mockAuth = MockAuthServer(
    appClock,
    mockServerStorage,
    offline: offline,
    controls: controls,
  );
  final auth = AuthRepository(
    api: AuthApiClient(mockAuth),
    tokens: TokenStore(
      clientStorage ?? PlatformCredentialStorage(namespace: 'toga.mock.client'),
    ),
    clock: appClock,
  );
  final studyBackend =
      studyStorage ?? clientStorage ?? PlatformCredentialStorage.study();
  final study = EncryptedPrivateStorage(studyBackend);
  final effectiveUnitsRevision = unitsRevision == 1
      ? controls.revision
      : unitsRevision;
  final mockLessons = MockLessonTransport(
    unitsRevision: effectiveUnitsRevision,
    controls: controls,
  );
  final mockSubmissions = MockSubmissionTransport(
    mockAuth,
    mockLessons,
    mockServerStorage,
    offline: offline,
    controls: controls,
  );
  final lessonController = LessonController(
    LessonRepository(LessonApi(mockLessons), LessonStore(study)),
    appClock,
    initialMode: offline ? LessonMode.offline : LessonMode.online,
    submissions: SubmissionRepository(
      SubmissionApi(submissionTransport ?? mockSubmissions),
      OutboxStore(study),
      auth,
      appClock,
    ),
  );
  final sessionController = SessionController(auth, appClock);
  var staleContentSelected =
      controls.scenario == MockServerScenario.staleContent;
  return TogaApp(
    demoLearners: mockLearners,
    mockServerControlsBuilder: (_) => MockServerControlsSheet(
      controls: controls,
      onScenarioChanged: (scenario) {
        if (scenario == MockServerScenario.denyRefresh &&
            sessionController.session != null) {
          controls.consumeDenyRefresh();
          unawaited(sessionController.expireSession());
        }
        final staleContent = scenario == MockServerScenario.staleContent;
        if (staleContentSelected && !staleContent) {
          unawaited(lessonController.clearStaleRejections());
          controls.setRevision(unitsRevision);
        }
        staleContentSelected = staleContent;
        if (staleContent && unitsRevision == 1) controls.setRevision(2);
        mockLessons.setUnitsRevision(
          unitsRevision == 1 ? controls.revision : unitsRevision,
        );
        unawaited(
          lessonController.load(
            controls.online ? LessonMode.online : LessonMode.offline,
          ),
        );
      },
      onOnlineChanged: (online) => unawaited(
        lessonController.load(online ? LessonMode.online : LessonMode.offline),
      ),
      onRevisionChanged: (revision) {
        mockLessons.setUnitsRevision(revision);
        unawaited(
          lessonController.load(
            controls.online ? LessonMode.online : LessonMode.offline,
          ),
        );
      },
      onClockChanged: () {
        sessionController.onResume();
        lessonController.refreshLeaseCountdown();
      },
      onResetServerRecords: mockSubmissions.resetServerRecords,
      onClearLocalCache: lessonController.clearCachedLessons,
    ),
    createLessonController: () => lessonController,
    createSessionController: () => sessionController,
  );
}
