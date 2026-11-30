# AI use and submission record

## AI assistance disclosure

OpenAI Codex was used as a coding and writing assistant in this assessment workspace. The user supplied the task direction and reviewed/steered the work through follow-up requests. AI assistance included:

- Reviewing the supplied assessment kit and project implementation for engineering, security, scenario-evaluation, delivery, and leadership requirements.
- Implementing and discussing Flutter mock-server controls and related quiz/session behavior in the existing app and tests.
- Drafting `ENGINEERING_REVIEW.md`, `SECURITY.md`, `EVALUATION.md`, `DELIVERY_PLAN.md`, `LEADERSHIP.md`, and this record from repository/assessment evidence.
- Using shell/file inspection to check code, fixtures, test names, repository metadata, and documentation formatting. No external production system or live backend was accessed.

AI output is a proposal, not independent validation. The human submitter remains responsible for reviewing code and claims, running required checks, confirming privacy/security behavior on native devices, and deciding what to submit. Do not include secrets, learner answers, or private credentials in prompts or final evidence.

## Effort log

Effort was not separately timed, so elapsed hours are **not recorded**. Work completed in this workspace included:

| Work area | Activity |
|---|---|
| App and mock behavior | Iterative Flutter implementation/review of session expiry, stale revision, submission status, learner switching, and persistent mock-server controls. |
| Automated evidence | Inspected and updated unit/widget test coverage alongside implementation; this document does not claim a fresh full-suite run. |
| Assessment writing | Prepared engineering review, security assessment, 12-group evaluation matrix, delivery plan, leadership response, and submission record. |
| Validation | Ran `git diff --check` for the documentation files as they were created. Native iOS/Android release builds and a complete evaluation run are not evidenced here. |

## Repository and revision

- **Repository:** [https://github.com/MalkeetBhangu/toga](https://github.com/MalkeetBhangu/toga)
- **Working branch observed:** `main`
- **Base commit observed before these uncommitted changes:** `a406a8e5c086e9bf6694a77882b1424620d0753d`
- **Final submission commit:** pending. The working tree contains uncommitted code, tests, and documentation; the base commit above is not the final submission revision.
- **Demo video:** pending; no video file was found in the repository at the time of writing.
- **Build artifact:** not attached to this repository record.

After preparing the final submission, update the final commit SHA and link to the exact demo video/artifact location. Keep repository URLs credential-free and do not commit tokens, signing assets, or private learner data.

## Reproducible submission record

Use the pinned toolchain in `AGENTS.md` / `pubspec.yaml`. From the repository root:

```sh
flutter --version
flutter pub get
dart format --set-exit-if-changed .
flutter analyze
flutter test
flutter run -d <device-id>
```

For a native demo, record device model/OS, build mode, commit SHA, and the exact steps. Demonstrate sign-in, cached/offline behavior, a saved draft after process restart, submission/reconciliation, stale-content decision, 24-hour lease expiry using mock clock controls, and account switching with unsynced answers. Keep mock API state intact when demonstrating a lost response. Clearly label mock responses as simulated. Add the final video link here; do not claim it exists until recorded and reviewed.

Before submission, capture:

```text
Final commit SHA:
Repository URL:
Flutter/Dart versions:
Commands run and results:
Device(s) and OS version(s):
Demo video link:
Artifact link (if provided):
Known limitations / NOT RUN items:
```

Current limitations and evidence gaps are tracked in `SECURITY.md`, `EVALUATION.md`, and `DELIVERY_PLAN.md`. Update this record after the final checks so it describes the actual submitted tree rather than this in-progress workspace.
