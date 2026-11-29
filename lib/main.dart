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
import 'data/secure/token_store.dart';
import 'dev/mock/mock_auth_server.dart';
import 'dev/mock/mock_learners.dart';
import 'dev/mock/mock_lessons.dart';
import 'dev/mock/mock_submissions.dart';
import 'domain/lesson.dart';
import 'repositories/auth_repository.dart';
import 'repositories/lesson_repository.dart';
import 'repositories/submission_repository.dart';

void main() {
  if (kDebugMode) {
    WidgetsFlutterBinding.ensureInitialized();
    runApp(createMockApp());
  } else {
    runApp(const TogaApp());
  }
}

Widget createMockApp({
  SecureCredentialStorage? clientStorage,
  SecureCredentialStorage? serverStorage,
  SecureCredentialStorage? studyStorage,
  SubmissionTransport? submissionTransport,
  Clock clock = const SystemClock(),
  bool offline = const bool.fromEnvironment('TOGA_MOCK_OFFLINE'),
  int unitsRevision = const int.fromEnvironment(
    'TOGA_MOCK_UNITS_REVISION',
    defaultValue: 1,
  ),
}) {
  final mockAuth = MockAuthServer(
    clock,
    serverStorage ?? PlatformCredentialStorage(namespace: 'toga.mock.server'),
    offline: offline,
  );
  final auth = AuthRepository(
    api: AuthApiClient(mockAuth),
    tokens: TokenStore(
      clientStorage ?? PlatformCredentialStorage(namespace: 'toga.mock.client'),
    ),
    clock: clock,
  );
  final study =
      studyStorage ?? clientStorage ?? PlatformCredentialStorage.study();
  final mockLessons = MockLessonTransport(unitsRevision: unitsRevision);
  return TogaApp(
    demoLearners: mockLearners,
    createLessonController: () => LessonController(
      LessonRepository(LessonApi(mockLessons), LessonStore(study)),
      clock,
      initialMode: offline ? LessonMode.offline : LessonMode.online,
      submissions: SubmissionRepository(
        SubmissionApi(
          submissionTransport ??
              MockSubmissionTransport(
                mockAuth,
                mockLessons,
                study,
                offline: offline,
              ),
        ),
        OutboxStore(study),
        auth,
        clock,
      ),
    ),
    createSessionController: () => SessionController(auth, clock),
  );
}
