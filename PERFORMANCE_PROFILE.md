# Profile-mode smoke evidence

**Run date:** 2026-11-29 (Asia/Kolkata)  
**Toolchain:** Flutter 3.35.7, Dart 3.9.2  
**Build mode:** profile  
**Scope:** Startup/login and demo-learner modal only. This is a small emulator smoke sample, not a performance benchmark or production SLO result.

## Android

- **Device:** Android emulator `sdk_gphone64_arm64`, Android 16 / API 36, 1080 × 2400, density 420.
- **Build/run:** `/Users/gurdassingh/development/flutter-3.35.7/bin/flutter run --profile -d emulator-5554`.
- **Interaction:** Start at login, open and close the **Choose a demo learner** modal ten times. The modal reports that demo learners are unavailable in this non-debug build; no account data or lesson list was loaded.
- **Capture:** Reset Android `dumpsys gfxinfo`, repeat the ten modal cycles, then read `dumpsys gfxinfo com.toga.toga`.
- **Observed:** 204 rendered frames; 11 janky (5.39%); frame-time percentiles reported by Android: p50 16 ms, p90 18 ms, p95 21 ms, p99 32 ms. Renderer: Skia/OpenGL.

These results describe this emulator and this short UI path only. Emulator scheduling, the small frame count, Android's frame accounting, and lack of a production workload limit comparison. No CPU, memory, startup-time distribution, network, or lesson/quiz scrolling benchmark was collected. There is no agreed performance budget yet, so the result is descriptive and does not establish pass/fail performance.

## iOS

- **Device:** iPhone 17 Pro simulator, iOS 26.5.
- **Build/run:** `/Users/gurdassingh/development/flutter-3.35.7/bin/flutter run --profile -d EBF97DB5-19C2-4B37-A5BE-CE68A29ED9C3`; simulator launch verified with `xcrun simctl launch ... com.toga.toga` (process started).
- **Result:** Profile app installed and launched to the login surface.
- **Not covered:** No sign-in, lesson/quiz flow, Keychain secure-storage smoke test, iOS frame-time capture, physical-device run, archive signing, or App Store validation.

This replaces “iOS was not run” only for the limited profile launch. Native secure-storage and release validation remain outstanding.

## Important limitation and follow-up

Mock authentication is intentionally wired only in debug mode. The profile build therefore shows “Sign-in is unavailable in this build,” and cannot reach lessons without changing the release-safety boundary or introducing a separately controlled benchmark fixture. Do not enable debug mock accounts in profile/release to improve this measurement. A future benchmark should use a test-only fixture injected outside production artifacts, exercise lesson list/detail/quiz/review and scrolling, collect Flutter frame timings plus memory/startup data, repeat on physical Android and iOS devices, and compare against agreed budgets.
