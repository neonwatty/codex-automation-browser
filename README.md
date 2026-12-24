# Codex Automation Browser

Browse Codex automations by project, workflow, schedule and status. Projects opens first. Types lists workflows across every project, with independent search and frequency filters. Tasks, Agenda and Results keep the current project scope. The [read-only MVP](docs/read-only-mvp.md) describes what the local reader can verify and what still needs testing before phone access.

## Try the fictional demo

Use Node 22.22.3 or a recent Node 24 release, npm and Git. Run these commands at the repository root.

```sh
npm ci
npm start
```

Open [the demo](http://127.0.0.1:4318). The demo uses fictional data and a fixed date in Phoenix. It works without Codex installed. Try Orchard → Filters → Dependabot to see a paused task, then clear the filter and open the latest result.

## Read your own Codex automations

On the Mac running Codex, use the same install and run a separate local server.

```sh
npm run live
```

Open [the private local view](http://127.0.0.1:4319). Each page load and refresh reads from `$CODEX_HOME`, defaulting to `~/.codex`. Tap the update time to refresh in place. The view also refreshes every minute while visible and when returning to the tab. These updates preserve your selection and filters. A full browser reload starts over in Projects. Stop the server with Control-C.

**Keep live mode on a trusted computer.** The page includes automation names, folder names, schedules, run titles, timestamps and inbox statuses. Titles can contain sensitive text. Live mode never reads inbox summaries or prompts. Any local process able to reach the listener could read them. Live mode binds to IPv4 loopback and has no login or tunnel support. Never publish the served HTML or forward this port. A [private phone deployment](docs/read-only-mvp.md#private-phone-pilot) needs a separate authenticated origin.

The reader depends on the local Codex SQLite schema and Node's built-in SQLite module. Node may print an experimental warning. A missing or incompatible automation database returns an error. No replica, background job, credentials or write access to Codex are required.

## Mac companion

The [Bonsai menu bar app](mac/README.md) runs a separate read-only service on loopback. It shares the [BonsaiKit](Shared) package with iOS. The authenticated Swift origin serves production. Node remains available for manual rollback. Keep the local listener off the tunnel.

## Mobile interactions

Open Types → Dependabot to see matches grouped by project, including paused schedules. Swipe right within a detail page to go back or use the back button. Pull down at the top of a live list to refresh. The app leaves the screen edges for browser gestures and respects reduced motion.

The [native SwiftUI prototype](ios/README.md) has separate simulator tests and shares the read-only data contract. It is optional for web development.

## Development

```sh
npm run format
npm run check
```

| When                  | What runs                                                                                                             |
| --------------------- | --------------------------------------------------------------------------------------------------------------------- |
| Install               | `npm ci` configures the native hooks under `.githooks` and preserves custom hooks.                                    |
| Pre-commit            | Staged whitespace, file guards, Python and shell syntax, ESLint, Stylelint, Prettier, Swift formatting and SwiftLint. |
| Pre-push              | `npm run check` runs web checks including both Knip modes. On macOS the hook then runs `npm run check:swift`.         |
| PR, push, or dispatch | GitHub Actions runs the web checks on Node 22 and 24 and the native checks on macOS.                                  |

Checks run when you open, reopen or push commits to a PR, including drafts, regardless of the target branch. Only pushes to `main` and tags trigger independent runs. You can also start checks manually.

**Bonsai PR verification** passes only when the Node 22 and 24 matrix and the native checks succeed. It is advisory until the owner approves making it a required check. Pushes and manual runs keep the same checks and skip the aggregate under a separate name.

Install Python 3 for the hook and CI syntax checks. Use `npm test` for SQLite fixtures, HTTP behavior and bundled UI interaction tests. Run `npm run lint`, `npm run knip` or `npm run knip:production` for individual checks. Warnings fail lint. Keep text files within 300 physical lines and JavaScript functions within 60, including whitespace and comments. Only the generated package lock is exempt from the text file limit.

Keep private snapshots, local logs, access settings and real automation fixtures outside this repository. The filename guard cannot detect personal data pasted into source files. Review the staged diff before publishing.

### Swift checks

On macOS select full Xcode with an iPhone simulator running iOS 26 or newer. Install Python 3, XcodeGen and SwiftLint. From the repo root run

```sh
brew install xcodegen swiftlint
npm run setup:periphery
npm run check:swift
```

Pre-commit uses lint-staged to check the staged Swift content, preserving unstaged edits. Run `xcrun swift-format format -i <path>` to fix formatting and review the diff before staging. SwiftLint treats warnings as errors, checks unused parameters and limits function bodies to 60 lines of code, excluding blank lines and comments. The repository guard limits each file to 300 physical lines, including comments.

The setup command verifies the SHA-256 digest of the [Periphery 3.8.0 release](https://github.com/peripheryapp/periphery/releases/tag/3.8.0) and installs it into the ignored `.tools` directory for this checkout. Hooks never install tools. Rerun setup after changing versions or creating a worktree.

### Dead code and release checks

The macOS pre-push hook and CI run both web Knip modes and two strict Swift scans. To investigate a failure, run the corresponding command.

- `npm run periphery` builds the Debug simulator app with unit and UI tests. It runs the shared and Mac package tests and checks the combined iOS, Mac, package and test indexes.
- `npm run periphery:production` builds the unsigned iOS app and Mac executables in Release with tests excluded. A reference from a test or a Debug-only branch cannot keep a production declaration alive.

Each scan combines fresh iOS indexes with separate SwiftPM Debug and Release indexes, verifies coverage of the expected Swift files and fails on findings. The Mac Release scan uses the native SwiftPM engine because Xcode 27’s default engine omitted the Release index in local testing. Review each finding, including possible runtime entry points, before deleting code. Avoid blanket exclusions and baselines. SwiftLint also checks unused imports and declarations in the Debug app. The full check rehearses the unsigned archive and runs tests on a temporary simulator with fixture hosts. On other platforms the pre-push hook leaves native checks to macOS CI.

Periphery reads the platform-independent BonsaiKit declarations once from the iOS build and combines them with SwiftPM consumer references. Duplicate declarations and missing source coverage fail the scan. Revisit the index selection before adding platform-specific declarations to BonsaiKit.

Run `python3 scripts/test-swift-checks.py` to exercise partial staging, private files, syntax errors, line limits, unused declarations and test-only references in iOS, Mac and shared targets in a disposable project. Run `git hook run pre-push` to exercise the local gate without pushing.

The [BonsaiKit package](Shared) owns the native inventory, grouping, search, sorting and counts. Run `swift test --package-path Shared` for the standalone package suite. Run `npm run check:mac` for the Mac build, service tests and synthetic Node parity checks. See the [Bonsai roadmap](docs/roadmap.md) and the [autonomous-work skill](.agents/skills/autonomous-work/SKILL.md).
