# Scenario evaluation

This matrix maps the assessment kit’s 12 named scenario groups and their named variants to implementation and evidence. Evidence refers to checked-in test coverage or code inspection; it does **not** claim that a full device run was performed. There is no end-to-end scenario runner or captured device trace in this repository. Run commands from the repo root; the listed test files are the repeatable trace entry points.

**Evidence labels:** **Test** = automated unit/widget assertion exists; **Code** = implementation inspection only; **Gap** = expected behavior is absent, incomplete, or not demonstrated end to end.

| # | Scenario group and variants | Result / evidence |
|---|---|---|
| 01 | **Online success** — Learner A; revision 1; five answers; submit | **Test:** `test/unit/submission_repository_test.dart` exercises persisted submission/acknowledgement flow; `test/unit/mock_server_controls_test.dart` covers mock success behavior. `SubmissionApi` validates acknowledgement fields. **Gap:** no full sign-in-to-accepted-result device trace. |
| 02 | **Offline and process death** — cached lesson; answer two; terminate/relaunch; restore session | **Test:** `test/unit/lesson_controller_test.dart` covers restored/private lesson state and lease behavior; `test/unit/auth_repository_test.dart` covers restore/expiry. `LessonStore` persists drafts and position. **Gap:** process kill/relaunch on device and offline UI trace not automated. |
| 03 | **Duplicate triggers** — rapid submit; manual retry concurrent with app resume | **Test:** `test/unit/submission_repository_test.dart` covers serialized submissions and persisted operation keys. **Code:** repository sync guard and stable snapshot/key. **Gap:** simultaneous real UI triggers and server-record count are not integration-tested. |
| 04 | **Lost response** — server commits, response lost; terminate/relaunch without resetting mock records; retry | **Test:** `test/unit/mock_server_controls_test.dart` “commits once and loses the first acknowledgement”; repository tests cover same-key reconciliation/recreation. **Gap:** combined process-death trace against persistent mock server records is not automated. |
| 05 | **Refresh variants** — concurrent old-token 401s; late old-generation 401; refresh endpoint returns 401 | **Test:** `test/unit/auth_repository_test.dart` covers concurrent/late 401s, one shared refresh, bounded retry, and denied refresh. **Gap:** encrypted draft recovery after same-account reauthentication is not demonstrated; payload encryption is not implemented. |
| 06 | **Dependency variants** — 429 `Retry-After: 1` then success; repeated 503; repeated timeout; malformed 200; Retry-After beyond budget | **Test:** `test/unit/mock_server_controls_test.dart` covers 503/429, timeout, malformed acknowledgement; `test/unit/submission_repository_test.dart` covers retry bounds and acknowledgement handling. **Gap:** each listed timing permutation is not separately captured as a full trace. |
| 07 | **Changed lesson revision** — start revision 1; server moves to revision 2; submit old revision with new key | **Test:** repository stale-content test verifies blocked stale submission; lesson widget/controller tests cover revision update/review/reset behavior. Mock revision selection is persisted by controls. **Gap:** no single end-to-end trace spans revision switch through learner decision. |
| 08 | **Logout race** — hold Learner A fetch/sync; warn on unsynced work; switch to B; release A callback | **Test:** `test/unit/submission_repository_test.dart` checks old learner snapshot cannot send; `test/widget/learner_picker_test.dart` covers switching; `test/unit/lesson_controller_test.dart` covers generation/cleanup. **Gap:** delayed network callback combined with account switch is not fully integrated. |
| 09 | **Access variants** — direct private route without session; unknown lesson/foreign submission; spoof `user_id`; advance protected lease past 24h | **Test:** auth tests cover expired lease and mismatched demo-account grant; lesson/submission tests cover access ownership. **Code:** router guards private routes. **Gap:** exhaustive unknown-route, body-spoof, and server-side authorization tests require a real API; offline lease is a client policy, not server revocation. |
| 10 | **Security inspection** — persisted records/preferences/logs; mock vs production configuration; release networking | **Code:** `SECURITY.md` records observed storage/auth boundaries and gaps; logger contract forbids secrets/answers; main selects mock services in debug. **Gap:** private payloads lack explicit vetted encryption/separate key management; no automated storage/log scan or release artifact audit is checked in. |
| 11 | **Migration variants** — import `legacy_private_v1`, relaunch; corrupt record; missing storage key | **Test:** `test/unit/legacy_private_migration_test.dart` covers valid migration, owner mismatch, and failure-safe deletion. **Gap:** restart-after-migration, corrupt-current-record recovery, and missing-key UX are not all covered; key-loss recovery policy is unfinished. |
| 12 | **UI and lifecycle** — narrow screen; 200% text; semantics; delayed fetch then navigate/change lesson; repeated resume | **Test:** widget suites cover learner picker, lesson list/review, and main flow; controller tests cover lifecycle/session generations. **Gap:** no explicit narrow/200% text/semantics audit, held-fetch dispose test, repeated resume stress test, or captured accessibility trace. |

## Reproduction commands

```sh
flutter test test/unit
flutter test test/widget
flutter run -d <device-id>
```

For manual mock scenarios, use the debug-only **Mock server controls** panel. Select the scenario, frequency, connectivity, latency, revision, and clock offset needed by the row; observe the lesson/quiz UI and mock active-fault summary. For group 04, keep mock state intact across app process termination. Record device, build mode, selected controls, action sequence, observed result, and test output when producing assessment evidence.

## Overall result

The repository contains meaningful unit/widget evidence for persistence, auth refresh, submission retry, stale revisions, migration, and learner isolation. It does not yet demonstrate all 12 groups as complete reproducible traces. A limited Android profile-mode login/modal frame sample and iOS simulator launch are recorded in [PERFORMANCE_PROFILE.md](PERFORMANCE_PROFILE.md); they do not cover lesson/quiz performance or complete native flows. Principal blockers remain encrypted draft/outbox payload design and missing integration/device evidence for process death, timing races, accessibility, and release artifact inspection. Treat rows marked **Gap** as not verified, not as passing.
