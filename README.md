# Codex Automation Browser

Browse Codex automations by project, workflow, schedule and status. Projects opens first. Tasks, Agenda and Results keep the current scope. The [read-only MVP](docs/read-only-mvp.md) describes what the local reader can verify and what still needs testing before phone access.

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

Open [the private local view](http://127.0.0.1:4319). Each reload reads from `$CODEX_HOME`, defaulting to `~/.codex`. Check the read time in the header. Reloading resets the view to Projects. Stop the server with Control-C.

**Keep live mode on a trusted computer.** The page includes automation names, folder names, schedules, run titles and available inbox summaries. These can contain sensitive text. Any local process able to reach the listener could read them. Live mode binds to IPv4 loopback and has no login or tunnel support. Never publish the served HTML or forward this port.

The reader depends on the local Codex SQLite schema and Node's built-in SQLite module. Node may print an experimental warning. A missing or incompatible automation database returns an error. No replica, background job, credentials or write access to Codex are required.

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
