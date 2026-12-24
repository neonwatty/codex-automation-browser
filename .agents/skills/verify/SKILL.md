---
name: verify
description: Exercise a changed Bonsai user journey in the built app or service with synthetic data. Use for product verification, realistic failure and recovery checks, and reporting what a user would observe. Respect assessment-only requests.
---

# Verify Bonsai

Start from the user's goal. Identify the affected screen or endpoint, the expected visible outcome and the most consequential realistic failure. Record the checkout, revision, local changes and build under test. Reuse matching evidence from the same revision and environment. Leave general engineering checks to the [existing workflow](../../../README.md#swift-checks).

## Exercise the product

1. Choose the smallest relevant journey below. Use synthetic data, placeholder hosts and a disposable simulator or fixture process. Avoid `--local`, `npm run live`, private configuration and deployed services. Verification alone grants no permission to publish, change routing, distribute builds or mutate Codex.
2. Drive the built product through its actual controls or HTTP routes. Observe the normal result, provoke the failure and check recovery. Check the visible state alongside independent request or storage evidence where available. Distinguish UI observations, model assertions and service responses.
3. Preserve the first failure before retrying. If a layer cannot be exercised, identify the missing proof. Clean up owned resources even on failure.

## Pick a journey

- **Refresh and expiry** — Launch `--owner-recovery-fixture`. Check the original in Runs. Refresh from Projects after each observation. Expect titles only with a warning, then a connection error retaining read 2, then the original and suggestion on read 4. Open its report-only preview. Refresh again from Projects. Expect sign-in and no private tabs. [ConnectionTests](../../../ios/Tests/ConnectionTests.swift) cover overlapping reads and timestamps. Use `--refresh-fixture` for both refresh controls on both directories.
- **Report origin** — Compare an actionable original with a later quiet reply. Check [scheduled turn matching](../../../mac/Tests/BonsaiServiceTests/ScheduledResponseTests.swift) and [digest rules](../../../Shared/Tests/BonsaiKitTests/RunOutcomeTests.swift). Only the original can establish a verified result. Partial, missing, mismatched or unverified results stay visible outside the digest. `--owner-fixture` exercises projection. `--runs-fixture` assigns categories in advance.
- **Coverage and drafts** — Follow a suggestion from Runs, compare its source and overlap with Coverage, then preview fresh and reference drafts. Unknown and excluded cells stay out of gaps. Missing prompts prevent adaptation. Authority stays report only, with no submit control. Check flag, archive, undo and relaunch for session-only changes.
- **Grouped schedules** — With `--browse-fixture`, search River. Expect two schedules, one missing its next run and zero paused. Check paused-only Meadow, Cancel versus Apply, independent tabs and search on return. Confirm [multi-tag grouping](../../../Shared/Tests/BonsaiKitTests/InventoryTests.swift) preserves unique totals.
- **Mac reads** — Use the [synthetic HTTP and SQLite fixtures](../../../mac/parity.js). Expect owner GETs, denied unauthorized reads, rejected writes, no prompts or summaries in inventory and unchanged source bytes. Check recovery after a failed read. Never point a fixture at the user's Codex home.
- **Web changes** — Run `npm start` only for the fictional demo. Confirm the owned listener before opening it. In an existing browser session use one temporary tab sequentially, close it and stop the owned server. Check grouping and back navigation. [Bundled UI tests](../../../browser.test.js) simulate failed refresh and retry.

## Run selectively

Use the [iOS scheme](../../../ios/project.yml) and [temporary simulator lifecycle](../../../scripts/check-swift.py) with XcodeGen and iOS 26+. From `ios/` in an isolated fixture copy with the adjacent Shared package, use a newly created simulator's UDID and a fresh scratch directory. Select the affected test, for example

```sh
xcodegen generate
xcodebuild test -scheme AutomationBrowser -parallel-testing-enabled NO \
  -destination "platform=iOS Simulator,id=${UDID:?}" \
  -derivedDataPath "${SCRATCH:?}/DerivedData" \
  AUTOMATION_HOST=example.invalid ACCESS_HOST=example.cloudflareaccess.com \
  -only-testing:DirectoryTests/CoverageTests/testOwnerRecoveryAndExpiry
```

Confirm the named test actually ran. For model or service questions use `swift test --package-path Shared` or `npm run check:mac` from the root when existing results leave a gap. Avoid repeating a passing suite for a second report.

## Report the result

Lead with the largest user-visible risk. Give the revision, fixture, exact actions or command, expected and observed outcomes, first failure, retry, cleanup and remaining gaps. Link sanitized evidence in the [handoff](../autonomous-work/handoff-checklist.md) when applicable. Delete only the simulator, scratch data and processes created for this run.

Simulator fixtures cannot establish deployed service compatibility, real OAuth, cellular refresh, VoiceOver focus, one-handed reach or beta upgrade behavior. Reserve those for an authorized [physical device check](../../../ios/README.md#checks) with the owner. Report them as unverified until observed.
