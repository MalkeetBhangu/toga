# toga

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Assessment login

Use Flutter 3.35.7 and Dart 3.9.2. Run `flutter pub get`, then `flutter run -d <device-id>`. The default entry point, `lib/main.dart`, enables the simulated API in debug mode.

- For email sign-in, use `learner-a@example.com`, `learner-b@example.com`, or `learner-c@example.com` with the shared synthetic password `toga-demo-123`. Confirm the verified learner with **Continue** to open Lessons.
- **Choose a demo learner** exercises the same session gate without typing credentials. Confirm **Switch learner** or **Sign out** to clear the active client session.
- Restart with a session active to exercise refresh. To simulate an offline restart, launch with `--dart-define=TOGA_MOCK_OFFLINE=true`. A valid 24-hour lease opens the existing learner’s cached lessons and progress. After expiry, **View downloaded lessons** opens the public cache without answers. Automated tests inject in-memory storage and a controllable clock.

This slice follows the login and session requirements in sections 03–05 of the AIRMAN AI Senior Flutter Developer Assessment. The PDF references a separate kit with account fixtures and API contracts. The `example.com` accounts and the three auth endpoints are local stand-ins for that kit. The debug mock persists its own synthetic server tickets in a separate secure-storage namespace so it can simulate server-side refresh across app restarts.

The UI listens to injected `ChangeNotifier` controllers. The auth repository handles generation checks and refresh sharing. A single secure record holds the active learner, offline lease and refresh credential. Access tokens live only in memory. Protected requests need an access token even during the offline lease.

Run `flutter analyze` and `flutter test` to verify the slice. Tests cover rejection of invalid credentials and mismatched account grants, restoration, lease expiry, sign-out and switch confirmation, and concurrent or delayed authentication failures.

Native debug smoke test passed on a Pixel 6 emulator running Android 16 (API 36): sign-in restored the learner after force-stop, account switching changed learners, and sign-out persisted after restart. A separate Flutter 3.35.7 profile run launched on Android 16 emulator and iPhone 17 Pro simulator (iOS 26.5). Android's short login/demo-modal sample rendered 204 frames, with 5.39% janky frames (p50 16 ms, p95 21 ms); profile sign-in is unavailable, so lessons were not measured. iOS validation was launch-only: secure storage, lesson flows, frame timings, physical-device behavior, and release signing remain unverified. See [profile evidence](PERFORMANCE_PROFILE.md). [Secure storage setup](https://pub.dev/packages/flutter_secure_storage/versions/10.3.4)

## Lessons and quiz flow

After sign-in, the Lessons screen shows the two seeded lessons. Open a lesson, then select **Start quiz** or **Resume quiz**. Answers and the current question are saved as you work; reopening the quiz restores the saved position and the lesson revision attached to that draft.

The debug-only **Mock server controls** button is in the Lessons app bar. It can set simulated connectivity (Online/Offline), speed (Fast/Slow), server revision, fault frequency, and clock offset; it also offers mock-record and cache reset actions and shows the active fault. These controls change the simulated service and are not the removed lesson-list **Online / Offline cached / Empty / Error** view selectors.

The catalog and learner drafts use the platform secure-storage plugin, with draft keys scoped by verified learner ID. This does not yet implement the assessment’s separate application-layer encryption/key-management design; see [SECURITY.md](SECURITY.md). Sign-out or account switching clears that learner’s drafts and outbox after confirmation.

After the final question, **Review** lists the saved answers and lets the learner jump back to edit. **Submit** persists a complete answer snapshot with a stable operation key before sending. Offline submissions remain queued across restart and retry in the foreground when connectivity returns. The app shows **Submitted** only after validating and saving the simulated server acknowledgement. An acknowledged submission displays the **server-provided score**; it is not a local score. A stale revision stays blocked until the learner reviews or starts the new revision.

Review locks the snapshot after Submit and shows queue state, numbered attempts, recoverable failures, or reconciliation when a previous request may have reached the server. Retry and reconciliation reuse the operation key.

On the Android 16 Pixel 6 emulator, the debug app saved an answer while offline, advanced to question two, then restored the answer count and question position after force-stop and relaunch. Profile-mode evidence and its limits are documented in [PERFORMANCE_PROFILE.md](PERFORMANCE_PROFILE.md).
