# Bonsai handoff checklist

Use this with the [autonomous-work skill](SKILL.md) before handoff and on resume. Mark each check pending, passed, failed, blocked or inapplicable with a reason. Attach sanitized evidence to the approved plan.

- [ ] Record the goal, owner, acceptance criteria, permitted actions and separate holds on publication, merge, routing, distribution and mutations.
- [ ] Verify the worktree, branch, exact HEAD, staged and unstaged changes, new files and ownership. Identify the recovery checkpoint. Distinguish local, merged, deployed and device-verified results.
- [ ] Record the strongest failure tested, exact commands, expected and actual results, time and tested revision. Include skipped checks, original failures, retries and unresolved findings.
- [ ] For PRs, record the link, current target and tip, effective merge base, reviewed head, independent review result and required CI links. Recheck the head and effective base before advancing. Re-review changed diffs. Refresh target-dependent checks when the target moves.
- [ ] If queued, verify required checks on the current candidate. Record the merged revision, triggered jobs and independently verified result. A replacement candidate needs fresh evidence.
- [ ] For an approved rollout, verify the exact artifact, target, intended behavior and denial or recovery case. Identify the rollback trigger, fallback, cleanup and owner. Keep unapproved rollout steps on hold.
- [ ] Name the next action, responsible owner and any remaining dependency or decision. A handoff preserves existing authorization and holds.
