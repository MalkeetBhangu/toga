import 'package:flutter/material.dart';

import '../controllers/lesson_controller.dart';
import '../controllers/session_controller.dart';
import '../domain/learner.dart';
import '../ui/screens/login_screen.dart';
import 'router.dart';
import 'theme.dart';

class TogaApp extends StatelessWidget {
  const TogaApp({
    super.key,
    this.createSessionController,
    this.createLessonController,
    this.demoLearners = const [],
    this.mockServerControlsBuilder,
  });

  final SessionController Function()? createSessionController;
  final LessonController Function()? createLessonController;
  final List<Learner> demoLearners;
  final WidgetBuilder? mockServerControlsBuilder;

  @override
  Widget build(BuildContext context) {
    final createSessions = createSessionController;
    Widget buildEntry(BuildContext context) => createSessions == null
        ? const LoginScreen()
        : SessionGate(
            createController: createSessions,
            createLessons: createLessonController,
            demoLearners: demoLearners,
            mockServerControlsBuilder: mockServerControlsBuilder,
          );

    return MaterialApp(
      title: 'Toga',
      debugShowCheckedModeBanner: false,
      theme: buildTogaTheme(),
      routes: {Navigator.defaultRouteName: buildEntry},
      onGenerateInitialRoutes: (_) => [
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: Navigator.defaultRouteName),
          builder: buildEntry,
        ),
      ],
    );
  }
}
