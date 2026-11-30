# Delivery and release plan

## Current delivery state

This repository is an assessment/demo Flutter app with a debug mock service, not a production-connected release. Flutter/Dart are pinned to 3.35.7/3.9.2, package version is `1.0.0+1`, and Android/iOS project folders exist. No CI workflow, Fastlane lane, store configuration, signing setup, backend environment, or release automation is checked in. Do not distribute a production build until the release gates below are met. In particular, see [SECURITY.md](SECURITY.md): private draft/outbox payload encryption and separate key management are not implemented.

## Milestones and exit gates

| Milestone | Work | Exit evidence |
|---|---|---|
| M0 — Demo baseline | Freeze Flutter/Dart and dependencies; retain synthetic accounts and debug mock only for demonstrations. | `flutter analyze`, unit/widget tests, and demo flows pass on a named emulator/device; known gaps listed in [EVALUATION.md](EVALUATION.md). |
| M1 — Release design | Select production API/auth, app identifiers, minimum OS versions, privacy/data-retention policy, support owner, and release channels. | Approved architecture and privacy/security review; no synthetic credentials or mock-only assumptions in release configuration. |
| M2 — Security and backend readiness | Implement vetted encrypted draft/outbox storage and key lifecycle; configure HTTPS and server authorization, refresh rotation/revocation, idempotency, monitoring, and backup/restore policy. | Threat review closed or accepted; security tests and backend contract tests pass; incident contacts and rollback/kill switches exercised. |
| M3 — Automated build and test | Add CI for pinned toolchain, formatting, analysis, tests, and signed-artifact staging. Protect signing credentials and restrict release workflow permissions. | Reproducible Android AAB and iOS archive from a tagged commit; CI logs and artifact hashes retained; no secrets in repository/logs. |
| M4 — Internal acceptance | Install candidate builds on supported physical devices and OS versions; run [EVALUATION.md](EVALUATION.md) scenarios, accessibility checks, upgrade/install, offline and storage-loss checks. | Signed acceptance record, resolved release-blocking bugs, crash-free smoke run, verified privacy disclosures and support path. |
| M5 — Staged rollout | Publish to internal, then limited beta, then gradually increase production percentage. Monitor crashes, auth/refresh failures, submission reconciliation, and support reports at each gate. | Defined owner approves each expansion; rollback/stop criteria remain clear; no unresolved data-loss or cross-learner privacy issue. |
| M6 — Operations | Maintain release notes, support and incident runbooks, dependency/toolchain updates, and periodic restore/security exercises. | On-call contact, incident log, version support policy, and post-incident follow-up maintained. |

Milestones are ordered gates, not calendar commitments. Assign owners and dates when a production backend, distribution account, and support team are selected.

## CI/CD proposal

There is no CI/CD configuration in the repository today. Implement the following in the chosen CI provider; do not commit signing keys or credentials.

1. **Pull request:** install the pinned Flutter 3.35.7/Dart 3.9.2 toolchain, run `flutter pub get` without dependency upgrades, `dart format --set-exit-if-changed .`, `flutter analyze`, `flutter test`, and a debug build. Add coverage thresholds after a baseline is measured.
2. **Protected main:** repeat checks, build unsigned Android/iOS release artifacts, scan dependencies and generated artifacts, and verify mock-only controls are absent from production artifacts. Retain commit SHA, tool versions, test reports, and artifact hashes.
3. **Release tag:** require protected-environment approval; sign artifacts using CI-managed credentials (Android upload key and Apple signing assets), build Android AAB and iOS archive, attach symbols, validate bundle identifiers/version/build numbers, and upload to private/internal distribution first.
4. **Promotion:** use store-managed staged rollout after acceptance. Stop promotion on a release-blocking incident; never auto-promote solely because a timer elapsed. Keep prior stable artifacts and release metadata available for rollback.

Suggested repository commands (the project has no checked-in test devices or CI runners):

```sh
flutter pub get
dart format --set-exit-if-changed .
flutter analyze
flutter test
flutter build appbundle --release --build-name=<version> --build-number=<build>
flutter build ipa --release --build-name=<version> --build-number=<build>
```

Signing and store upload require platform accounts and certificates configured outside the repository. Validate command support against the pinned Flutter toolchain when implementing CI.

## Android release checklist

- [ ] Confirm `applicationId`, app label, version name/code, minimum/target SDK, permissions, network security config, and app links for the production environment.
- [ ] Configure Play App Signing and a protected upload key in CI; verify key backup/ownership and rotation/recovery contacts. Keep keystores/passwords out of source control and build logs.
- [ ] Confirm release manifest excludes debug/mock controls, synthetic accounts, test endpoints, verbose diagnostics, and cleartext traffic; inspect the produced AAB rather than relying only on source review.
- [ ] Validate encrypted-storage behavior, Android backup/data-extraction rules, device-lock behavior, and upgrade/migration on supported API levels and physical devices.
- [ ] Build a release AAB; verify package/version/signature; upload to internal testing; exercise install, upgrade, sign-in, offline lease expiry, queued submission recovery, logout, and account switching.
- [ ] Complete Play privacy/data-safety declarations, content rating, screenshots, release notes, staged rollout percentage, crash reporting, and rollback owner.

## iOS release checklist

- [ ] Confirm bundle identifier, display name, version/build, deployment target, entitlements, URL schemes, associated domains, and production environment settings.
- [ ] Configure App Store Connect team, distribution certificate/profile or managed signing, and CI access with least privilege. Keep signing material and API keys in the CI secret manager.
- [ ] Review Keychain accessibility and iCloud/device backup behavior for private study data; validate device-lock, reinstall, upgrade, migration, and key-loss cases on supported iOS versions/devices.
- [ ] Build and export a release archive; inspect entitlements, embedded configuration, symbols, and archive signature; verify debug/mock controls and synthetic accounts are absent.
- [ ] Upload to TestFlight; exercise sign-in, offline access/expiry, submission retry/reconciliation, logout/account switching, accessibility, and supported device layouts.
- [ ] Complete App Store privacy details, age rating, export compliance, review notes, release notes, phased release setting, crash reporting, and rollback owner.

## Rollout and rollback

Use internal distribution first, then a small beta cohort, then staged production release. At every stage, check crash-free sessions, startup failures, authentication/refresh error rate, submission acknowledgement and reconciliation rates, sync retry exhaustion, storage failures, and support reports. Set numeric alert thresholds before launch from a baseline and product SLO; this repository has no production telemetry or baseline to justify numbers yet.

Pause expansion for any confirmed cross-learner data exposure, private-data loss, invalid acknowledgement accepted as success, broad sign-in failure, or sustained crash increase. Roll back by halting store rollout and returning users to the last compatible stable release where platform policy permits. For server-side faults, disable affected API behavior or revoke compromised credentials; client rollback alone cannot undo leaked data or server writes. Preserve operation keys and server audit data when reconciling submissions; never clear an uncertain outbox merely to make the UI appear healthy.

## Incident response

1. **Detect and record:** on-call owner opens an incident, records UTC start/build/platform/cohort, symptoms, scope, and data types involved. Preserve relevant redacted logs and request/operation IDs; never collect answers, tokens, passwords, or raw private payloads in the incident channel.
2. **Contain:** pause rollout. Disable the affected endpoint/feature or revoke/rotate credentials as appropriate. For suspected account/data exposure, restrict affected sessions and preserve evidence before cleanup. Do not ask users to uninstall or clear app data until recovery implications are understood.
3. **Assess:** determine affected app versions, learners, stored/outbox records, and whether server-side actions committed. Security/privacy incidents follow applicable organizational and jurisdictional notification requirements, with counsel/privacy owner deciding deadlines and recipients.
4. **Recover:** deploy a reviewed fix or restore the last compatible service/app version. Reconcile uncertain submissions by stable operation key; protect local drafts during reauthentication or upgrade. Verify recovery on a test account before broad rollout resumes.
5. **Close:** communicate status through the approved support channel, document root cause and impact, add regression tests/alerts, track corrective actions with owners/dates, and run a post-incident review.

Before production, name the incident commander, security/privacy contact, engineering on-call, store release owner, and customer-support channel; agree on escalation and notification procedures. These roles are currently unassigned in this repository.
