# Bonsai roadmap

Bonsai helps people answer three questions from a phone. What runs next for a project? Which automations need attention? What happened on the last recorded run?

**Delivery order** — Integration, Swift diagnostics, reliability, private comparisons and staging checks (#7–12) precede the final preflight (#13a–c) and service preparation (#14–15). Production installation and cutover require a separate decision (#13d–e). Write-back follows a verified transition, then iOS UX and event integrations.

**Node remains the primary read-only service**, comparison reference and rollback option. Limit backend changes there to maintenance. New backend features belong in Swift. Preflight merges leave production unchanged.

## First audit

The audit compared repository history, pending changes, source, test definitions and release instructions. It did not run builds, tests, live requests or mutations. Runtime results below come from earlier work. Repeat them on the integrated revision before release.

- **Web and Node, previously deployed.** The protected pilot served fresh Codex metadata through Cloudflare Access and Tunnel. Projects opens first. Types groups workflows across projects. Tasks, Agenda and Results support drill-down. Visible pages refresh automatically and on return. The development preview lacks the private origin's authentication.
- **iOS, internal TestFlight only.** Bonsai 0.1.0 (2) with the Original Eclipse artwork was distributed internally. Earlier simulator checks covered authenticated reads and both refresh controls on Projects and Types. Access and tunnel activity corroborated device use. Aggregate counters cannot identify a particular gesture or client.
- **Source, inspected locally.** Both checkouts share a committed base with the native prototype. At the initial audit they had overlapping uncommitted iOS, validation and CI changes. The primary contains build 2. The companion still declares Flywheel build 1 and replaces local iOS models with a shared package. Distribution does not establish a reproducible source checkpoint.
- **Swift, local prototype.** The menu app, read-only SQLite reader, HTTP service, change monitor and shared models exist in the companion checkout. Earlier web, Swift, integration and simulator suites, Mac packaging and unsigned iOS archive checks passed there. A private comparison found no payload differences in one sample. Origin authentication used synthetic identities.
- **Write-back, isolated experiments only.** A loaded Desktop worker used native tools to create, resume, reschedule, pause and delete disposable project automations. Reactivating an exhausted one-time schedule preserved identity and history. Independent reads confirmed changes. No product write interface has shipped.

## 1. Codebase integration

**Product and engineering manager** owns sequencing, acceptance evidence and release recommendations. **iOS and UX** owns the beta and device experience. **Mac and shared core** owns service parity and diagnostics with the **web** maintainer. **Write-back** owns isolated reliability work. The **project maintainer** owns Swift tooling, Codex project organization and release approvals.

- [x] **Checkpoint separately.** Preserved independent local revisions of the iOS beta and companion after verifying each branch with fixture data and unsigned archives. Record the revision, checks, exceptions and fallback for each release without publishing private data.
- [x] **Integrate in reviewable steps.** Start from the Bonsai checkpoint. Bring over shared models and Mac code, then adapt iOS imports and remove duplicate models. Reconcile project generation, simulator selection, asset allowlists, privacy manifest, release preflight, tests and CI explicitly. Preserve Bonsai artwork, registered identity, callback and build sequence. Verify landscape sign-in and refresh tests still run.
- [ ] **Prove recovery.** Rebuild from a clean checkout with fixtures and run the checks below. Compare inventory decoding, grouping, ordering and status counts in both clients. If a step regresses, revert that step and retest the two checkpoints separately.
- [ ] **Rename the remote after integration.** The local project is already organized under Bonsai. With approval, rename the GitHub repository after integration is green, then update remotes, documentation and CI references. Verify worktrees, hooks, service references and a clean build after each step. Restore prior names and references on failure. Keep app identifiers stable.

### Engineering gates

The primary checkout now has [native Git hooks and a macOS CI job](../README.md#swift-checks). Local verification passed on the primary checkout. Hosted checks passed on the baseline, shared package and Mac integration, including synthetic parity and cross-platform reference checks.

- [x] **Pre-commit** — Check staged whitespace, private filenames, file size, formatting and lint. A disposable Git fixture verified partial staging, a bad index with a clean working copy, 300 versus 301 physical lines and 60 versus 61 lines of Swift function body code.
- [x] **Swift** — Strict swift-format and SwiftLint cover the current iOS app and tests. SwiftLint analysis covers the app after compiling BonsaiKit and caught an unused fixture. Strict Periphery checks cover Debug with tests and Release without tests. Both scans include the shared package, Mac service, command-line tool and menu app. Disposable fixtures distinguish test-only references from code used by just one app. Review runtime entry points and justify narrow exclusions.
- [x] **Pre-push and CI** — The primary Mac hook passed the web check, both Knip modes, native checks, unsigned fixture archive, simulator unit and UI tests. CI verified Node 22 and 24 and macOS, including hook regression fixtures, package tests, Mac packaging and synthetic HTTP and parity checks. Require green CI for every integration. Use no live data or credentials.

## 2. Swift request diagnostics (#7)

**Mac and shared core** owns a local, opt-in history for the authenticated Swift origin. The [diagnostics console](../mac/README.md#local-request-diagnostics) retains the latest 256 entries in memory until process exit. Production traffic remains on Node, so this cannot yet measure live phone refreshes.

- [x] Capture one entry per authorized inventory read with time, response status, duration and validated client, build and refresh hints where available. Keep ambiguous traffic unknown. Treat hints as untrusted metadata. Exclude identities, addresses, raw requests, queries, tokens and inventory.
- [x] Verify repeated pulls, toolbar and automatic refresh hints with fixtures. Check failed reads, missing hints, bounded retention, restart and output failure. A blocked diagnostic reader must never stall requests. Disable the option and restart the fixture origin to discard history.
- [ ] **iOS and web, later** — Send explicit hints in approved client releases. Before live use, validate them through the tunnel and compare individual device gestures with entries.

## 3. Swift parity and recovery (#8)

**Mac and shared core** owns the [fixture recovery rehearsal](../mac/README.md#fixture-recovery-rehearsal). Keep the menu listener local. Only the separately authenticated origin is eligible for future routing.

- [x] Compare ordered payloads with Node under a common clock, zone and labels. Reject unstable input. Require zero differences on stable, readable fixtures, including committed WAL updates, equal sort keys, missing metadata and daylight saving transitions.
- [x] Exercise database contention, incompatible schema, recovery on the next read and watcher replacement. Fail visibly without writes, stale data or a sample fallback.
- [x] Verify synthetic owner access and denials on every resource. Rehearse policy changes, key rotation, restart and restoration on the same isolated port. Stop before any deployment or traffic change. Revert a regressing PR and repeat its checks.

### Pre-cutover work

- [x] **#9 · SQLite reliability** — Read stable, closed WAL fixtures without creating support files. Confirm cold-to-active reads, unchanged source bytes, fail-closed limits and rejection of unstable input. Keep private Node comparisons away from missing WAL support files.
- [x] **#10 · Service readiness** — Package the [authenticated origin](../mac/README.md#standalone-authenticated-origin), verify startup, shutdown, restart, suspension recovery, fresh reads and resource use with fixtures. Keep machine-wide sleep, login registration and real device checks distinct from process tests.
- [x] **#11 · Private parity** — The [Release observer](../mac/README.md#observing-a-real-schedule-change) matched ordered Node results on stable input spanning a real schedule change. Keep private results local and repeat on the candidate.
- [x] **#12 · Dedicated staging** — The [isolated rehearsal](../mac/STAGING.md) covered owner access, denials, Safari, native development-build refresh, expiry, disconnect, outage recovery, brief sleep and a Node fallback. Key retirement used synthetic keys. Mac login and sustained sleep remain open.

### Final preflight and separate rollout decision (#13)

- [x] **13a · Mac reader** — Preserve project grouping on large closed thread databases. Require bounded page reads, unchanged bytes, no support files created and recovery through a writer restart.
- [x] **13b · Operations** — Inspect service supervision, ingress and key refresh. Rehearse process recovery and rollback in isolation. Keep the [operating procedure](../mac/CUTOVER.md) separate from private evidence.
- [x] **13c · Engineering** — Repeat Release parity, independent review and all web and native checks. Merge the reviewed revision only on green and verify target CI. Record completion privately against the actual merge revision.
- [x] **#14 · Mac and shared core** — Add [automatic public key refresh](../mac/README.md#automatic-verification-keys) to the authenticated origin. Verify overlap, retirement, throttling and bounded outage recovery. Preserve offline fixtures.
- [x] **#15 · Operations** — Prepare [managed startup, authenticated health checks and rollback tooling](../mac/OPERATIONS.md). Rehearse offline against fixtures. Defer Mac login testing and production registration.
- [ ] **13d · Release owner** — Decide on deferred checks, signing-key maintenance and service supervision. Require explicit approval for installation, routing and immediate rollback. Only the authenticated origin is eligible. Keep Node running.
- [ ] **13e · Operations and clients** — Verify browser and phone behavior after the approved switch. Observe for 24 hours. Restore Node immediately on access, availability, freshness or parity regression and verify allowed and denied reads. Keep write-back disabled.

## 4. Write-back

The **write-back** team starts after the approved Swift transition is verified. Product integration depends on a trusted companion and separate authorization for changes.

Earlier duplicate submissions, including concurrent ones, produced one mutation in a single worker. Lost receipts, delayed completion and caller restart after submission recovered without resending. These results do not guarantee idempotency. After Desktop restarted, a queued request waited until the worker opened. Desktop itself could wake it in the background. No supported standalone wake was demonstrated.

- [ ] Use a dedicated skill that accepts structured requests only. Store request ID, payload fingerprint, exact target, expected prior state and outcome in a separate durable local ledger. Validate allowed operations, reject conflicting reuse and stale edits, and serialize per target. Keep Codex authoritative. Use native tools only. Verify the resulting schedule, identity and history independently against local records and definitions.
- [ ] Recheck Desktop ownership at submission. Writer locks and filesystem events are version-sensitive hints and can miss transitions. Use `codex queue` once for a ready dedicated worker and listen for completion events. For unloaded or unknown state, offer explicit handoff with the same request ID. On a one-shot timeout, reconcile before any retry. Test stale locks, unload races, closed Desktop, unchanged focus and selection, and compatibility after updates.
- [ ] With approved disposables, repeat duplicates across lost context, conflicting edits, lost receipts and late completion. Interrupt submission, restart Desktop mid-operation and test a full Mac reboot. Require one verified effect or a visible unresolved state, no blind replay, unchanged unrelated records and verified cleanup. Validate conversation follow-ups separately.
- [ ] Start with opt-in pause and resume. Preview the target and effect. Earlier operations took roughly 11–19 seconds. Allow navigation while pending and distinguish handoff, approval, offline, failed, uncertain and verified states. Confirm pause clears planned times and resume restores a valid next run. Then consider rescheduling and reactivation, creation from templates, creation from scratch and finally confirmed deletion with a history warning.

**Write release gate** — Keep controls disabled until recovery and independent verification pass. If results diverge, disable new submissions, reconcile outstanding requests and retain read-only access. Never automatically reverse a completed mutation.

## 5. iOS UX

Begin the broader redesign after write-back passes its release gate.

- [ ] **iOS and UX** — Keep Projects first and Types one tap away. Search by automation and group, use filter sheets with cancel, and show scheduled, paused and missing-next-run counts. Test paused-only groups and tasks spanning types. An active task without a next run needs an explanation before calling it complete.
- [ ] **iOS and UX** — Lead details with status, next run, schedule and latest recorded result. Collapse history and technical fields. Show relative and exact times. Never infer job success from archive status or invent future occurrences. Confirm back navigation preserves search and filters.
- [ ] **iOS and web** — Test on a physical phone over cellular and in Safari. Check large text, VoiceOver, dark mode and reduced motion. Pull and tap on both native tabs. Each completed action advances the update time once. Overlapping requests coalesce. Temporary failure retains stale data with retry. Expired native access clears data and prompts sign-in. Verify web foreground refresh after a scheduled run and sleep.

**Beta gate** — Require green checks, unsigned rehearsal, signed archive validation, a higher build number and approval for internal distribution. Confirm upgrade, login, refresh and disconnect on device before widening access. On regression stop distribution, use the last working eligible beta or rebuild its checkpoint with a higher number, and keep the web reader available.

## 6. Event integrations

After the iOS redesign, evaluate GitHub, Dependabot and Sentry events. Workflow labels do not connect external services.

- [ ] **Product owner** — Define permissions, deduplication and whether an event can trigger work before connecting a source.

## Deferred decisions and exclusions

- The product owner should confirm any persistent log retention and whether explicit handoff is acceptable for the first write pilot. Unattended cold start remains open.
- Defer favorites, notifications, run-now actions, and instruction editing.
- Keep the reader Codex-only and metadata-only. Exclude prompts, transcripts, a hosted inventory replica, direct storage edits and scheduled polling for write requests.
