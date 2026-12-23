# Bonsai roadmap

Bonsai helps people see what runs next, understand what happened and decide which gaps in a project's automation coverage are worth filling.

**Phase 3 is the first complete product milestone.** On an iPhone, an owner can browse schedules, audit runs, identify a gap and preview a single proposed automation. Codex stays read-only throughout Phases 0–3. Isolated delegation research can proceed in parallel without delaying this milestone.

| Phase | Deliverable                                                                        |
| ----- | ---------------------------------------------------------------------------------- |
| 0     | Verified Swift service on the Mac with a tested rollback                           |
| 1     | Native Projects and Types redesign in internal TestFlight                          |
| 2     | Runs inbox with traceable outcomes and a daily digest                              |
| **3** | **Complete read-only product with Coverage, recommendations and request previews** |
| 4     | Reliable Codex delegation piloted with pause and resume                            |
| 5     | Creation of one approved automation at a time                                      |
| 6     | Optional event integrations, notifications and follow-up links                     |

**Platform direction** — Build the product in SwiftUI, the Swift Mac companion and BonsaiKit. The web UX is in maintenance only. The authenticated Swift origin serves production. Retain Node as a comparison reference and rollback option. Keep the existing inventory contract compatible with that fallback.

## First audit

The audit compared repository history, pending changes, source, test definitions and release instructions. It did not run builds, tests, live requests or mutations. Runtime results below come from earlier work. Repeat them on the integrated revision before release.

- **Web and Node, previously deployed.** The protected pilot served fresh Codex metadata through Cloudflare Access and Tunnel. Projects opens first. Types groups workflows across projects. Tasks, Agenda and Results support drill-down. Visible pages refresh automatically and on return. The development preview lacks the private origin's authentication.
- **iOS, internal TestFlight only.** Bonsai 0.1.0 (2) with the Original Eclipse artwork was distributed internally. Earlier simulator checks covered authenticated reads and both refresh controls on Projects and Types. Access and tunnel activity corroborated device use. Aggregate counters cannot identify a particular gesture or client.
- **Source, inspected locally.** Both checkouts share a committed base with the native prototype. At the initial audit they had overlapping uncommitted iOS, validation and CI changes. The primary contains build 2. The companion still declares Flywheel build 1 and replaces local iOS models with a shared package. Distribution does not establish a reproducible source checkpoint.
- **Swift, local prototype.** The menu app, read-only SQLite reader, HTTP service, change monitor and shared models exist in the companion checkout. Earlier web, Swift, integration and simulator suites, Mac packaging and unsigned iOS archive checks passed there. A private comparison found no payload differences in one sample. Origin authentication used synthetic identities.
- **Write-back, isolated experiments only.** A loaded Desktop worker used native tools to create, resume, reschedule, pause and delete disposable project automations. Reactivating an exhausted one-time schedule preserved identity and history. Independent reads confirmed changes. No product write interface has shipped.

## Phase 0 — Finish the Swift foundation

**Closed with a shortened observation window.** Swift serves production. The owner ended the [cutover watch](../mac/CUTOVER.md) early after confirming iPhone refresh. The full 24-hour check remains unverified. Mac login and sustained sleep testing remain deferred. Automatic key refresh is enabled. Verify live key rotation when it occurs.

### Codebase integration

**Product and engineering manager** owns sequencing, acceptance evidence and release recommendations. **iOS and UX** owns the beta and device experience. **Mac and shared core** owns service parity and diagnostics with the **web** maintainer. **Write-back** owns isolated reliability work. The **project maintainer** owns Swift tooling, Codex project organization and release approvals.

- [x] **Checkpoint separately.** Preserved independent local revisions of the iOS beta and companion after verifying each branch with fixture data and unsigned archives. Record the revision, checks, exceptions and fallback for each release without publishing private data.
- [x] **Integrate in reviewable steps.** Start from the Bonsai checkpoint. Bring over shared models and Mac code, then adapt iOS imports and remove duplicate models. Reconcile project generation, simulator selection, asset allowlists, privacy manifest, release preflight, tests and CI explicitly. Preserve Bonsai artwork, registered identity, callback and build sequence. Verify landscape sign-in and refresh tests still run.
- [ ] **Prove recovery.** Rebuild from a clean checkout with fixtures and run the checks below. Compare inventory decoding, grouping, ordering and status counts in both clients. If a step regresses, revert that step and retest the two checkpoints separately.
- [ ] **Rename the remote after integration.** The local project is already organized under Bonsai. With approval, rename the GitHub repository after integration is green, then update remotes, documentation and CI references. Verify worktrees, hooks, service references and a clean build after each step. Restore prior names and references on failure. Keep app identifiers stable.

#### Engineering gates

The primary checkout now has [native Git hooks and a macOS CI job](../README.md#swift-checks). Local verification passed on the primary checkout. Hosted checks passed on the baseline, shared package and Mac integration, including synthetic parity and cross-platform reference checks.

- [x] **Pre-commit** — Check staged whitespace, private filenames, file size, formatting and lint. A disposable Git fixture verified partial staging, a bad index with a clean working copy, 300 versus 301 physical lines and 60 versus 61 lines of Swift function body code.
- [x] **Swift** — Strict swift-format and SwiftLint cover the current iOS app and tests. SwiftLint analysis covers the app after compiling BonsaiKit and caught an unused fixture. Strict Periphery checks cover Debug with tests and Release without tests. Both scans include the shared package, Mac service, command-line tool and menu app. Disposable fixtures distinguish test-only references from code used by just one app. Review runtime entry points and justify narrow exclusions.
- [x] **Pre-push and CI** — The primary Mac hook passed the web check, both Knip modes, native checks, unsigned fixture archive, simulator unit and UI tests. CI verified Node 22 and 24 and macOS, including hook regression fixtures, package tests, Mac packaging and synthetic HTTP and parity checks. Require green CI for every integration. Use no live data or credentials.

### Swift request diagnostics (#7)

**Mac and shared core** owns a local, opt-in history for the authenticated Swift origin. The [diagnostics console](../mac/README.md#local-request-diagnostics) retains the latest 256 entries in memory until process exit. Keep diagnostics off in production. The health signal confirms an authenticated read without identifying the client or gesture.

- [x] Capture one entry per authorized inventory read with time, response status, duration and validated client, build and refresh hints where available. Keep ambiguous traffic unknown. Treat hints as untrusted metadata. Exclude identities, addresses, raw requests, queries, tokens and inventory.
- [x] Verify repeated pulls, toolbar and automatic refresh hints with fixtures. Check failed reads, missing hints, bounded retention, restart and output failure. A blocked diagnostic reader must never stall requests. Disable the option and restart the fixture origin to discard history.
- [ ] **iOS, later** — Send explicit hints in an approved client release. Before live use, validate them through the tunnel and compare individual device gestures with entries.

### Swift parity and recovery (#8)

**Mac and shared core** owns the [fixture recovery rehearsal](../mac/README.md#fixture-recovery-rehearsal). Keep the menu listener local. Route production traffic only to the separately authenticated origin.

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
- [x] **13d · Release owner** — Approved installation, routing and immediate rollback. Verified supervised Swift restart, both ingress configurations and the retained Node fallback. Switched only the upstream to the authenticated Swift origin.
- [x] **13e · Clients** — Verified production browser history and refresh, signed-out protection and both refresh controls in Projects and Types on the TestFlight phone.
- [x] **13e · Operations** — Verified authenticated reads, denials and ordered parity across a schedule change during the shortened watch. Stopped temporary monitoring and automatic rollback at the owner's request. Retain the manual Node fallback and keep write-back disabled.

**Exit** — Proceed with local read-only app work. Review the remaining operational risks before retiring the standby.

## Phase 1 — Native browsing redesign

- [ ] **Node retirement review** — The review within 24 hours of ending the watch favored retaining the standby. Before retirement, verify Swift and tunnel startup after login, recovery after sustained sleep, authenticated iPhone refresh and a Swift-only recovery path. Once ready, stop the standby separately from the connector, verify service and retain a restorable copy before removing the deployment. Preserve shared labels, tunnel settings and development tooling. Track web asset retirement separately.

- [x] **BonsaiKit** — Group schedules for native browsing using the existing Mac response. Respect explicit tags and project labels, refine name-derived families and preserve secondary tags. Count each automation once in the total even when it appears under multiple types.
- [ ] **Inventory review** — Compare the new group counts with the owner’s inventory and review ambiguous assignments before relying on them for Coverage.
- [x] **SwiftUI** — Keep Projects first and Types one tap away. Use serif screen headings, native lists, predictable primary actions and restrained list-to-detail transitions. Preserve search, filters and scroll position on return. Support search by group and automation, cancellable filter sheets and counts for scheduled, paused and missing-next-run states.
- [x] **SwiftUI** — Lead details with status, next run, schedule and latest recorded result. Collapse older history and technical fields. Show relative and exact times. Explain missing next runs without inventing occurrences or implying completion. Test paused-only groups and schedules spanning types.
- [ ] **Device checks throughout** — Verify one-handed use on a small iPhone, Dynamic Type, VoiceOver, light and dark appearances and Reduce Motion. Test cellular access and both pull and toolbar refresh on each tab. Coalesce overlapping requests and advance the update time once. Mark stale data and offer retry on temporary failure. Clear private data and prompt for sign-in on expired access.

**Exit and recurring beta checks** — Deliver an internal TestFlight build after green checks, unsigned rehearsal, signed archive validation, a higher build number and distribution approval. Confirm upgrade, login, refresh and disconnect on device. On regression stop distribution and use the last working eligible beta or rebuild its checkpoint with a higher number.

## Phase 2 — Run auditability

Discovery recovered summary text for 108 of 138 historical scheduled runs. In 10 of 35 comparisons, the stored summary differed from the original result. Of 25 quiet-sounding titles, 14 still had outstanding work or risks. These observations guide validation. They do not establish classifier accuracy across all workflows.

- [ ] **Mac companion** — Recover the original scheduled response when available. Preserve the run identity, timestamp, source and original outcome separately from later conversation activity. Label unverified summaries and missing results explicitly. Validate follow-up runs separately where individual execution records are missing.
- [ ] **BonsaiKit** — Parse execution, outcome, finding, summary, evidence, recommended action, confidence, action taken and suggested automation. At planning time, 15 of 22 active schedules request these fields. Validate real outputs across all four standardized families and support legacy, partial and malformed results.
- [ ] **Mac companion** — Expose bounded summaries and evidence through authenticated reads. Agree on retention and deletion before storing original outcomes. Keep transcripts and sensitive content out of inventory, diagnostics and test fixtures.
- [ ] **SwiftUI** — Add Runs as the third tab. Put explicit blockers and required decisions in Needs attention. Show meaningful or ambiguous results individually. Collapse only completed, confidently uneventful runs with no outstanding action or suggestion into a daily digest. Never infer success from a title or archive status.
- [ ] **SwiftUI** — Let users expand a run, inspect evidence and actions, and open its schedule. Keep read state, flags, archive and undo local to Bonsai. Provide accessible alternatives to swipe gestures.

**Exit** — Compare the inbox against manually reviewed outcomes across families. Verify that known actionable cases stay out of the digest, later replies cannot replace captured originals and missing summaries remain visible.

## Phase 3 — Coverage and recommendations

- [ ] **Mac companion and BonsaiKit** — Maintain project applicability and explicit exclusions separately from Codex schedules. Distinguish covered, missing, excluded and unknown combinations. An empty cell alone does not establish a gap. Match suggestions to existing schedules and flag possible duplicates.
- [ ] **SwiftUI** — Reach Coverage from both a project and the cross-project Types view. Provide a list alternative to the matrix. Link a run's suggested automation to the same review screen, retaining the source run and rationale.
- [ ] **Mac companion** — Provide an authorized, on-demand read of the current schedule prompt, separate from the inventory. Keep prompt text out of logs. Distinguish declared authority, such as local fixes or conditional merges, from reported actions and their evidence. Show unknown authority when unverified.
- [ ] **SwiftUI** — Preview one request using an existing schedule as a reference or starting fresh. Show the target project, source, proposed instructions, cadence and authority. Default to report only and never inherit elevated permissions. Clearly label drafts and leave submission unavailable.

**First complete product milestone** — On a physical iPhone, browse a project, audit a run, follow its suggestion, find the same gap through Coverage and review a single request. Verify both draft paths, exclusions and duplicate handling. Complete the flow with Codex Desktop delegation disabled and no changes to Codex. Repeat the device and beta checks from Phase 1.

## Phase 4 — Reliable Codex delegation

Product write-back follows the read-only milestone and requires separate authorization. Use a dedicated Codex Desktop conversation for the first pilot. Keep the phone focused on review and status.

Earlier duplicate submissions, including concurrent ones, produced one mutation in a single worker. Lost receipts, delayed completion and caller restart after submission recovered without resending. These results do not guarantee idempotency. After Desktop restarted, a queued request waited until the worker opened. Desktop itself could wake it in the background. No supported standalone wake was demonstrated.

- [ ] Use a dedicated skill that accepts structured requests only. Store request ID, payload fingerprint, exact target, expected prior state and outcome in a separate durable local ledger. Validate allowed operations, reject conflicting reuse and stale edits, and serialize per target. Keep Codex authoritative. Use native tools only. Verify the resulting schedule, identity and history independently against local records and definitions.
- [ ] Recheck Desktop ownership at submission. Writer locks and filesystem events are version-sensitive hints and can miss transitions. Use `codex queue` once for a ready dedicated worker and listen for completion events. For unloaded or unknown state, offer explicit handoff with the same request ID. On a one-shot timeout, reconcile before any retry. Test stale locks, unload races, closed Desktop, unchanged focus and selection, and compatibility after updates.
- [ ] With approved disposables, repeat duplicates across lost context, conflicting edits, lost receipts and late completion. Interrupt submission, restart Desktop mid-operation and test a full Mac reboot. Require one verified effect or a visible unresolved state, no blind replay, unchanged unrelated records and verified cleanup. Validate conversation follow-ups separately.
- [ ] **SwiftUI pilot** — Start with opt-in pause and resume. Preview the target and effect. Earlier operations took roughly 11–19 seconds. Allow navigation while pending and distinguish handoff, approval, offline, failed, uncertain and verified states. Confirm pause clears planned times and resume restores a valid next run.

**Write release gate** — Keep controls disabled until recovery and independent verification pass. If results diverge, disable new submissions, reconcile outstanding requests and retain read-only access. Never automatically reverse a completed mutation.

## Phase 5 — Fill one gap at a time

- [ ] **SwiftUI** — Extend the Phase 3 preview to review and approve one exact prompt, project, cadence and authority. Require a fresh review if the proposal changes. Show simple progress with optional details and allow the owner to leave and return.
- [ ] **Mac companion** — Validate adapting an existing schedule and drafting a fresh one through Codex. Start with Issue Triage. Check for duplicates before submission and independently verify the resulting definition and next run before marking the gap covered.
- [ ] **Interactive setup** — Validate a Sentry handoff in Codex on the Mac. Test waiting for sign-in, access verification, cancellation, interruption and resumption under the same request ID. Keep this path unavailable until intermediate states and completion are reliable.

**Exit** — Demonstrate one verified schedule per approved request, safe recovery from interrupted setup and a path back to prompt review and subsequent run history. No bulk creation or embedded chat.

## Phase 6 — Optional extensions

- [ ] Evaluate GitHub, Dependabot and Sentry events. Define permissions, deduplication and whether an event can trigger work before connecting a source.
- [ ] Evaluate opt-in notifications and validate opening the correct conversation in ChatGPT on iOS before offering follow-up links. Keep the run summary usable without a link.
- [ ] Explore cross-project recommendations using confirmed applicability, exclusions and prior outcomes. Preserve individual review.

## Deferred decisions and exclusions

- The product owner should confirm any persistent log retention and whether explicit handoff is acceptable for the first write pilot. Unattended cold start remains open.
- Defer favorites, run-now actions, editing existing instructions, rescheduling, reactivation and deletion. Any future deletion flow must explain history loss.
- Keep the base inventory metadata-only. Limit richer reads to the authorized summary and prompt views above. Exclude transcript browsing, a hosted inventory replica, direct Codex storage edits and scheduled polling for write requests.
