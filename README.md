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

Native smoke test passed on a Pixel 6 emulator running Android 16 (API 36) in debug mode. Email sign-in restored the verified learner after force-stop, account switching changed learners, and sign-out stayed in effect after a second restart. iOS was not run. Before verifying it, configure the plugin's Keychain Sharing entitlement for the iOS runner. [Secure storage setup](https://pub.dev/packages/flutter_secure_storage/versions/10.3.4)

## Assessment lesson list

Sign in online once to cache the two sample lessons. The **Online**, **Offline cached**, **Empty**, and **Error** controls exercise the simulated feed without changing device networking. Open a lesson to read its detail page, then select **Start quiz** or **Resume quiz**. Each saved change updates the lesson’s progress. A reopened quiz restores its question position and pinned lesson revision.

The small catalog and learner drafts use the existing platform secure-storage plugin. Catalog records are shared public content. Each learner’s answers and lesson snapshots are stored together under their verified ID. On Android, the app waits for the pinned plugin’s encrypted study writes to finish on disk before showing them as saved. Sign-out or account switching clears that learner’s private drafts and outbox after confirmation.

After question five, **Review** lists the saved answers and lets the learner jump back to edit any question. **Submit** persists the complete answer snapshot and its operation key together before making a request. Offline submissions stay queued across restart and are retried in the foreground when online. The app shows **Submitted** after it validates and saves the simulated API’s acknowledgement. A stale revision stays blocked until the learner chooses to start the updated lesson.

Review locks the snapshot after Submit. It distinguishes queued work, numbered send attempts, recoverable failures, and reconciliation when an earlier send may have reached the server. Both retry and reconciliation reuse the original operation key. The acknowledged view shows a separate, explicitly local score when the pinned revision has an answer key.

On the Android 16 Pixel 6 emulator, the app saved a quiz answer and advanced to question two in **Offline cached** mode. After force-stop and relaunch, it restored the answer count and reopened the quiz at question two.
