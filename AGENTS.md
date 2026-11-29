# AGENTS.md

Project: Flutter offline study/quiz app (assessment). Flutter 3.35.7 / Dart 3.9.2, pinned. No real backend: a simulated API (`lib/dev/mock/`) serves the supplied JSON.

## Folder structure
```
lib/
├── main.dart    # single entry point, with the simulated API enabled in debug mode
├── app/          # app.dart, router.dart (guards), theme.dart, config.dart
├── core/         # clock.dart, errors.dart, ids.dart, logger.dart
├── domain/       # immutable null-safe models (learner, session, lesson, draft, outbox_item, submission_ack)
├── data/
│   ├── remote/   # api_client.dart, auth_interceptor.dart, api_models.dart
│   ├── local/    # database.dart, draft_store.dart, outbox_store.dart, lesson_cache.dart
│   └── secure/   # token_store.dart, key_store.dart, crypto.dart
├── repositories/ # auth, lesson, draft, submission (only layer controllers call)
├── sync/         # sync_engine.dart, retry_policy.dart
├── controllers/  # Riverpod notifiers: session, lessons, quiz, submission
├── ui/           # screens/, dialogs/, widgets/
└── dev/mock/     # mock_server.dart, mock_adapter.dart, dev_panel.dart (debug only)
test/{unit,widget,scenarios}/   integration_test/   assets/seed/   docs/
```

## Layer rules
- ui -> controllers -> repositories -> data. `ui/` never imports `data/`. Controllers never import Dio or SQLite.
- `domain/` and `core/` import nothing from other layers. Models are immutable (`final`, `copyWith`).
- Only `main.dart` imports `dev/mock/`. Its debug branch is the only path that uses mock code. Release builds must not contain mock code or the dev panel.

## Non-negotiable behaviour
- Access token in memory only; refresh token and encryption key in secure storage.
- Drafts and outbox payloads are encrypted; all private data is namespaced by learner ID.
- Submit: atomically save the snapshot and a stable operation key BEFORE sending. Reuse the key for every retry; new key only for a new submission intent.
- Mark an outbox item acknowledged only after a valid server acknowledgement is saved.
- 401s share ONE refresh; each request retries once; late 401s from older token generations are handled.
- One foreground sync: max 3 attempts and 10 s total; use the injectable clock. Retry only 429/503/timeouts. Never retry validation, permission or STALE_CONTENT.
- On logout/account switch, bump the session generation so late callbacks cannot write or send for another learner.
- Never log tokens, credentials or answers. Never disable TLS validation in release code.

## Commands
- Run: `flutter run -d <device-id>`
- Analyze: `flutter analyze`
- Test: `flutter test` and `flutter test integration_test -d <device-id>`
- Format: `dart format --set-exit-if-changed .`

## Working rules for AI tools
- Make small changes, one layer at a time, and explain each decision.
- Add or update a test for every behaviour change.
- Do not add dependencies without asking; keep exact versions (no `^`).
- Do not touch secrets or signing files.
