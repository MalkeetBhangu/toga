# Team leadership response

## Decision: pause beta expansion and investigate

The incident CSV is synthetic and observational, not proof beta_18 caused each symptom. It is enough to stop increasing exposure: from 10:00 to 10:30 crash-free sessions fall from 98.8% to 92.6%, refresh calls rise from 12 to 205, pending-sync reports from 2 to 26, and a symbolicated sample shows setState-after-dispose. An unverified report says a previous learner’s name appeared after account switching. Treat it as a possible privacy incident until disproved.

Pause rollout, preserve redacted diagnostics and build/configuration, and reproduce the report with controlled account switching. Do not ask users to clear app data, which could destroy recoverable drafts or evidence. The privacy/security owner determines notification obligations if exposure is confirmed. If reproducible or still credible, disable account switching or the affected private-progress path remotely; without a safe remote control, prepare a hotfix and keep beta paused.

## Organize the response

I would name one incident lead to maintain the timeline and decisions, with three focused workstreams:

1. **Session and privacy:** reproduce A-to-B switching with delayed fetch and sync callbacks; inspect session-generation checks, cleanup failures, and what UI state can survive. Do not log or copy learner answers or tokens.
2. **Refresh and sync:** reproduce resume/401 behavior under concurrency; measure refreshes per expired token generation and pending outbox transitions. Check retry bounds and whether an ambiguous submission is being retried with its original operation key.
3. **Lifecycle and release:** trace the reported disposed-widget stack, test navigation during held requests, and establish whether the crash and refresh spike share a cause or are separate regressions.

Each workstream returns evidence: build/device, steps, timestamps, redacted request/operation IDs, expected versus observed state, and a minimal reproducer. An independent reviewer checks the fix. Time-box triage, set status checkpoints, and keep one decision log to prevent conflicting changes.

## Communicate and decide with evidence

Tell product/support rollout is paused, the cross-account report is unverified but high severity, impact is under assessment, and when the next update will arrive. Do not claim “no data was exposed” prematurely. If confirmed, follow privacy/security notification procedures and give affected users clear guidance.

Resume only after the privacy path is fixed, tests cover delayed callbacks/account switches, concurrent refresh is bounded, sync retains stable keys, and relevant device checks pass. Start with a small internal cohort. Compare refresh rate, crashes, pending outbox counts, and account-switch reports with baseline; stop on cross-learner symptoms or material regression. Keep rollback available and reconcile uncertain submissions rather than deleting them.

## Team practices after containment

Run a blameless review of system conditions: missing race tests, unclear lifecycle/session ownership, weak alerts, or rollout gates that accumulated regressions. Assign owners and dates for deterministic delayed-callback tests, privacy-safe session/sync telemetry, release stop/rollback ownership, and an incident rehearsal. Pair on the first fix, then have its engineer lead regression-test review while security review stays independent.

The current app already has generation guards, shared refresh logic, stable submission keys, and focused unit/widget tests, but those controls do not prove the synthetic beta symptoms are fixed. The missing evidence is an integrated delayed-callback/account-switch trace and production-quality telemetry. I would state that limitation directly in the release decision.
