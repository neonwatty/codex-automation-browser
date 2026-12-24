---
name: autonomous-work
description: Plan and carry out approved Bonsai work through local verification, sequential pull requests or an explicitly approved rollout. Use when the user opts into autonomous mode or invokes this skill.
---

# Autonomous work in Bonsai

## Agree on the outcome

Read the [roadmap](../../../docs/roadmap.md) and [engineering checks](../../../README.md#swift-checks). Follow the current milestone order. Record the goal, owner, ordered changes, affected branches, dependencies, acceptance tests, rollback and stopping point. Reuse the user's existing approvals. Resolve missing decisions together before taking dependent actions.

Separate local work, commits, pushes, PRs, merges and release effects. State which actions the plan covers. Identify automatic effects of pushes and merges. Obtain explicit approval for releases, routing or access changes, live automation mutations and disruptive restart tests. A project move or working login grants no additional authority.

## Check readiness

- Verify repository roots, worktree linkage, status including untracked files, local revisions and the actual target branch. Preserve overlapping edits and independent checkpoints. Start integration from the current Bonsai iOS baseline. Preserve artwork, registered identity, OAuth callback and build history.
- Check tools, dependencies, native hooks, available simulator runtimes and review access. For remote work, verify current branch protections, required jobs, permissions and any queue or distribution effects. Report each gap with the first affected step and its owner.
- For an autonomous delivery plan, have an independent reviewer challenge the sequence, highest-risk failure, proof and rollback before implementation. Resolve material concerns and obtain approval for new scope or release effects. A request to plan, discuss or port this skill alone does not start that workflow.

## Keep evidence as you work

Use the `codex-pr-review-toolkit:review-pull-request` skill for independent peer review. Skip the standalone `codex review` CLI, including availability checks and retries. Start with the toolkit's focused reviewers and validate their findings.

Use the [handoff checklist](handoff-checklist.md) for each change and the overall outcome. Keep a durable, sanitized record with the plan. Record expected and observed results, timestamps, exact revisions, commands, relevant run links and unresolved gaps. Preserve the first failure and evidence from retries. Keep personal paths, private inventory, credentials and real service configuration out of the repository.

1. Work on one eligible change at a time. Test the strongest realistic failure as well as the happy path. Use synthetic data, temporary simulators and fixture hosts. With an existing browser session, reuse one temporary tab sequentially and close it afterward.
2. Run staged checks, the full web suite including both Knip modes and the native suite including both Periphery scans. Check the current app and all affected integrated packages. Confirm the hooks reject broken fixtures. Investigate every finding before removal. Keep runtime entry points and document any narrow exception.
3. For approved PRs, review the complete diff against the actual merge base, including new files before publication. Resolve confirmed findings, rerun affected checks and verify CI on the final head. If queued, verify the current merge candidate separately. After an approved merge, read back the target revision and check any triggered jobs before the next PR.
4. Stop at the approved boundary. Diagnose failed checks, preserve pending operations and pursue authorized recovery. Reconcile uncertain external effects before retrying. At resume, refresh Git and provider state and invalidate evidence affected by revision, base, build or environment changes.

## Apply the relevant release gates

- **Read service** — The authenticated Swift origin serves production. Retain Node for comparison and manual rollback. Compare both services in isolation with matching input and time. Require zero differences on stable input, authenticated access and denial checks, rotation, restart and rollback evidence before any approved switch. On regression, follow the [manual rollback procedure](../../../mac/OPERATIONS.md#restore-under-rollback-authorization) only under explicit rollback authorization. If protection is uncertain, keep access closed and escalate. Never route to a development listener.
- **iOS** — Rehearse unsigned with fixture hosts. A simulator pass does not verify device use. Follow the [internal beta checklist](../../../ios/TESTFLIGHT.md) only within the approved distribution scope. Verify the exact build, audience, sign-in, refresh, expiry and disconnect. Retain a known-good fallback.
- **Write-back** — Keep the reader read-only. Use only approved disposable targets and native operations. Test duplicate delivery, timeouts and recovery. Independently verify state and cleanup. Retain the request ID on handoff or uncertainty. Disable submissions on divergence.
