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

## Mobile interactions

Open Types → Dependabot to see matches grouped by project, including paused schedules. Swipe right within a detail page to go back or use the back button. Pull down at the top of a live list to refresh. The app leaves the screen edges for browser gestures and respects reduced motion.

The [native SwiftUI prototype](ios/README.md) has separate simulator tests and shares the read-only data contract. It is optional for web development.

## Development

```sh
npm run format
npm run check
```

| When                  | What runs                                                                                                                           |
| --------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| Install               | `npm ci` configures this checkout's Git hooks. Existing custom hooks are preserved.                                                 |
| Pre-commit            | Staged whitespace, private filename and file size checks, then lint-staged runs ESLint, Stylelint and Prettier on applicable files. |
| Pre-push              | `npm run check` runs full formatting, file guards, lint, tests and both Knip modes.                                                 |
| Push and pull request | GitHub Actions runs a clean install and the same checks on Node 22 and 24 using synthetic data.                                     |

Use `npm test` for SQLite fixtures, HTTP behavior and bundled UI interaction tests. Run `npm run lint`, `npm run knip` or `npm run knip:production` for individual checks. Warnings fail lint. Keep text files within 300 physical lines and JavaScript functions within 60, including whitespace and comments. Only the generated package lock is exempt from the text file limit.

Keep private snapshots, local logs, access settings and real automation fixtures outside this repository. The filename guard cannot detect personal data pasted into source files. Review the staged diff before publishing.
