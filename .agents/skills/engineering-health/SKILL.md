---
name: engineering-health
description: Assess Bonsai's engineering standards, automated checks, test debt, CI architecture, build reliability and release verification using existing repository and GitHub evidence. Use for engineering health audits, CI optimization planning and periodic reassessment.
---

# Engineering health

Assess how reliably and efficiently Bonsai detects regressions, integrates changes and produces releasable software.

Lead with the most consequential finding. Recommend improvements in priority order, with evidence and observable acceptance criteria.

## Operating boundaries

This skill is read-only.

- Use existing repository files, Git history, authenticated GitHub
  reads and previously recorded verification results.
- Do not edit files, install dependencies, execute builds or tests,
  create worktrees, dispatch workflows or rerun jobs.
- Do not modify GitHub settings, issues, PRs or schedules.
- Do not access live automation data, credentials or deployed
  services. Do not operate browsers or send messages.
- Report recommendations in the conversation and stop for review.

Implementation requires a separate user request.

## 1. Establish the baseline

Confirm the repository boundary with `git rev-parse --show-toplevel`. Follow applicable repository instructions and search hygiene.

Record:

- Assessment date and repository identity.
- Current branch, HEAD, staged, unstaged and untracked changes.
- GitHub's actual default branch and current revision.
- Divergence between the checkout and default branch.
- Relevant open PRs and concurrent work.
- Latest completed default-branch verification.

Use revision-specific Git reads when examining merged behavior. Avoid fetching or modifying local refs during the assessment.

Distinguish merged, locally implemented, CI-verified, deployed and device-verified behavior throughout the report.

If evidence is unavailable, identify the missing evidence and its effect on confidence.

## 2. Map the engineering checks

Trace each check from its definition through its callers. Identify where it runs, what it covers, what it costs and whether failure prevents integration.

Inspect these sources when present.

### Repository standards and web

- README.md
- package.json and package-lock.json
- .nvmrc and .prettierignore
- eslint.config.js and stylelint.config.js
- scripts/guard.js and scripts/check-syntax.py
- browser.test.js, demo.test.js and reader tests

Assess formatting, lint rules, warnings, file and function limits, syntax validation, type safety, dependency hygiene, private-file guards and test discovery.

Check both ordinary and production Knip configurations. Verify entry points and exclusions against actual runtime use.

### Swift and native applications

- Shared/Package.swift and Shared/Tests
- mac/Package.swift and mac/Package.resolved
- mac/Sources and mac/Tests
- ios/project.yml, ios/Tests and ios/UITests
- .swiftlint.yml
- scripts/check-swift.py
- scripts/periphery.py
- scripts/setup-periphery.sh
- scripts/test-swift-checks.py

Assess strict formatting, lint, compiler settings, concurrency, warning policies, package resolution and test coverage.

Verify that Periphery examines both Debug and Release, includes both consumers of BonsaiKit, detects missing indexes and excludes test references from production reachability.

Include the Mac companion, authenticated service, command-line executable, native C dependencies and iOS application.

Identify runtime entry points before recommending removal. Treat unused-code findings as candidates requiring investigation.

### Git hooks

- .githooks/pre-commit and .githooks/pre-push
- scripts/install-hooks.js
- Effective core.hooksPath and tracked executable modes
- Existing hook regression fixtures

Assess staged-content accuracy, partial staging, preservation of user hooks, linked-worktree behavior, platform differences and local feedback time.

Distinguish configured hooks from evidence that they executed.

### Builds and release handoffs

- mac/build.sh, mac/web.sh and mac/release.sh
- mac/package-origin.sh and native integration tests
- ios/preflight.py and ios/TESTFLIGHT.md
- mac/README.md, mac/CUTOVER.md and mac/STAGING.md
- docs/roadmap.md and repository skills

Trace production asset generation, Release compilation, packaging, signature verification, archive validation, distribution and rollback responsibilities.

Compare instructions for the primary service and fallback. Flag contradictory guidance and distinguish historical cutover procedures from current operating instructions.

Preserve Node inventory compatibility and rollback capability. Identify Swift-only capabilities and their expected behavior when the fallback service is active.

Separate fixture verification from real deployment, signing, routing, distribution and device evidence.

## 3. Assess CI architecture

Read all active workflow definitions and inspect authenticated GitHub evidence for:

- Workflow triggers, permissions and concurrency.
- Job dependencies, matrices, timeouts and runner selection.
- Effective branch protections and repository rulesets.
- Required status checks, bypasses and merge queue settings.
- PR head, synthetic merge, queue candidate and merged SHA.
- Deployment triggers and downstream handoffs.
- Action pinning, tool versions and dependency resolution.
- Logs, job summaries, annotations and retained diagnostics.

Trace the complete path from local commit through integration.

Identify checks that are missing, duplicated, expensive, silently skipped, insufficiently diagnostic or capable of passing without exercising their intended targets.

Distinguish overlapping work from checks that validate different configurations or integration revisions.

## 4. Measure current performance

Default to the latest 20 completed PR workflows and their corresponding push and default-branch runs where available.

Use a smaller sample when necessary. State the sample size, date range, workflow revisions and exclusions. Separate materially different workflow configurations.

Report available measures from existing evidence.

| Measure            | Calculation                                             |
| ------------------ | ------------------------------------------------------- |
| Feedback time      | Workflow creation to completion                         |
| Queue delay        | Job start minus job creation                            |
| Execution time     | Job completion minus job start                          |
| Critical path      | Longest dependent sequence of jobs                      |
| Runner consumption | Sum of job execution minutes by runner OS               |
| Duplicate work     | Overlapping checks for the same change                  |
| First-pass success | Successful initial attempts divided by initial attempts |
| Retry recovery     | Unchanged revisions passing after a failed attempt      |
| Failure detection  | Time until the first actionable failure                 |
| Test inventory     | Executed, passed, failed, skipped and expected tests    |
| Analysis coverage  | Expected versus analyzed or indexed sources             |
| Gate coverage      | Required checks versus intended integration checks      |

Report median and p90 timing where meaningful. Separate successful, failed and cancelled runs.

Do not infer flakiness from retries alone. Check revision, environment and failure evidence. Keep uncertain cases separate.

Do not equate test counts with behavioral or line coverage. Do not estimate monetary savings without applicable billing evidence.

## 5. Identify test and maintenance debt

Map existing tests to important engineering contracts.

Include:

- Shared serialization and inventory compatibility.
- SQLite reads, recovery and native adapter behavior.
- Authentication, denial and private-data boundaries.
- Swift and Node parity, packaging and rollback.
- iOS unit, integration and simulator UI coverage.
- Release-only behavior and conditional compilation.
- Hook rejection fixtures and unused-code detection.

Identify uncovered contracts, fragile timing assumptions, unexercised failure paths, skipped tests, stale fixtures and missing diagnostic evidence.

Distinguish demonstrated gaps from hypotheses.

Leave individual incident investigation, monitoring product design and customer journey design to their respective work.

## 6. Evaluate narrower change selection

Start from the complete existing verification suite.

Map changed paths to direct and transitive consumers. Consider source files, tests, generated inputs, configuration, assets, imports, package dependencies and build scripts.

Evaluate the following candidate boundaries:

| Change                                  | Coverage to preserve                                                |
| --------------------------------------- | ------------------------------------------------------------------- |
| Documentation                           | Applicable guards, syntax and formatting                            |
| Web assets or Node reader               | Web checks, both Knip modes and affected native integration         |
| iOS                                     | Native analysis, simulator, archive and cross-module reachability   |
| Mac or native C                         | Package tests, Release packaging, parity, rollback and reachability |
| Shared Swift                            | Both native consumers and their integration checks                  |
| Workflow, tooling or dependency changes | Full affected verification                                          |
| Unknown or ambiguous changes            | Full verification                                                   |

Treat this table as a starting hypothesis. Confirm dependencies against the current repository before recommending exclusions.

Account for renamed and deleted files, mixed changes, changed merge bases and incomplete diff information.

### Evidence required before narrowing

Propose a validation plan that:

1. Replays historical changes against the proposed selection.
2. Includes previously failed revisions and representative
   changes across each dependency boundary.
3. Compares proposed selection with full-suite results on
   identical revisions during a shadow evaluation period.
4. Exercises intentionally broken fixtures in a separately
   authorized implementation phase.
5. Preserves a conclusive integration result when jobs are
   legitimately omitted.
6. Falls back to full verification when selection is uncertain.

Require zero known missed relevant failures before recommending activation. Report the sample size and residual uncertainty.

Retain independent full-suite verification as a regression signal. Reassess selection after dependency changes.

## 7. Prioritize improvements

Classify findings by consequence and frequency.

- P0 — Integration can accept broken changes, required coverage
  is absent, or release and rollback instructions are unsafe.
- P1 — Significant reliability, diagnostic or feedback-time
  problems affect normal development.
- P2 — Maintainability, reproducibility and test debt create
  foreseeable future costs.
- P3 — Incremental improvements with limited current impact.

For each recommendation include:

- Evidence and affected revisions.
- Developer or release impact.
- Existing tooling that can be reused.
- Proposed change and expected benefit.
- Observable acceptance criteria.
- Dependencies, risks and rollback approach.
- Estimated effort when evidence supports it.

Prefer consolidating existing checks and improving their diagnostics before introducing additional tools or jobs.

## 8. Report and stop

Return a concise assessment containing:

1. Most important finding.
2. Repository and verification baseline.
3. Engineering standards and coverage matrix.
4. CI timing and duplication analysis.
5. Test debt and release readiness gaps.
6. Prioritized improvement plan.
7. Acceptance criteria and proposed measurements.
8. Dependencies, assumptions and unverified evidence.

Link findings to revision-specific files, workflow runs, jobs and applicable settings.

Use verified, partial, missing, unknown or inapplicable for individual controls. Explain each material rating.

When a previous assessment is available, show comparable changes in measurements and unresolved findings.

Do not produce an aggregate health score unless requested. Do not implement recommendations or initiate follow-up work.
