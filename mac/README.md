# Bonsai for Mac

The authenticated Swift origin serves production with Node retained for manual rollback. This checkout builds a separate menu-bar app and a command-line server. Both read local Codex metadata and serve the existing web client. Neither manages a tunnel, sends notifications, edits automations or keeps a replica. No running Node process is required by the Swift app.

## Build and run

Use macOS 14 or later, Xcode with Swift 6.2 or newer, and the repository's Node and npm versions. Run from the repository root. Node and esbuild bundle the existing web assets at build time.

```sh
npm ci
sh mac/build.sh
open mac/.build/Bonsai.app
```

This builds a local, ad hoc signed debug app. It doesn't select a signing team. The app appears in the menu bar and starts with the service stopped. Choose **Start local service**, then **Open browser**. **Refresh** performs a fresh read for the menu. The browser keeps its own existing refresh controls. **Stop** closes the listener. **Quit** exits Bonsai.

**Local settings** accepts an optional port from 49152 through 65535, a time zone identifier and an absolute path to a private labels file. Leave them blank for an OS-assigned port, the system zone and inferred labels. Settings are saved in local preferences when starting. The reader uses the process's `CODEX_HOME` or defaults to `~/.codex`. Finder launches generally use the default. No label contents or inventory are saved in preferences.

**Launch at login** and **Start service when Bonsai opens** are separate and off by default. Login registration uses the macOS main app service and may need approval in Login Items. Use a stable app location before enabling it. Disable it before moving or removing the app.

**Trust boundary.** The menu app serves only IPv4 loopback. Other local processes can read the names, project basenames and result titles. Use a trusted Mac. Never forward this listener. The app reports only its own binding. It makes no assumptions about a separately managed tunnel.

## What runs

- [BonsaiKit](../Shared) is a local Swift package shared with the iOS project. It owns the Codable inventory, opaque identities, counts, project and workflow grouping, directory search, sorting and recurrence descriptions. iOS consumes the server's formatted times and schedules. GRDB and Hummingbird stay in the Mac package.
- GRDB opens live databases read-only with query-only mode and a 250 ms busy timeout. For the inventory and web page, a single read transaction covers schedules and run metadata. A separate optional lookup reads only target thread folders. Connections close before response encoding. Inventory history contains only opaque key, title, status and time. The authenticated origin can read summaries and prompts separately through its [owner-only routes](#owner-only-run-reports).
- Each GET or HEAD for `/` or `/data` reads afresh. Missing or incompatible inventory returns 503. There is no demo fallback. The menu tracks the last successful read and errors, coalescing changes to the SQLite directory, database and WAL. Changes confined to thread metadata or the labels file appear on the next read.
- Hummingbird serves the same index template, bundled script and stylesheet as Node. The local handler checks the bound authority and rejects cross-site and forwarded requests. Both modes set no-store and the same browser security headers as the Node preview.

To run just the local server, build first and run `mac/.build/debug/Shadow serve` from the repository root. It prints the assigned loopback address. Stop with Control-C. Optional environment settings are `BONSAI_ZONE`, `BONSAI_PORT` and `BONSAI_LABELS`. The labels file uses the [Node format](../docs/read-only-mvp.md#private-phone-pilot). Icon values must contain two alphanumeric, underscore or hyphen identifiers. Keep the file outside the checkout.

## Standalone authenticated origin

Use `sh mac/package-origin.sh "$OUTPUT"` with a new absolute directory outside the checkout. It builds a local Release executable, verifies its code signature and bundles just the launcher, executable and three public assets. Keep the directory private and retain the previous known-good package. No credentials, database or automatic startup registration are included.

Run `"$OUTPUT/start"` from any working directory with an explicit absolute `CODEX_HOME` directory and absolute `BONSAI_ACCESS` file. This launcher always selects authenticated origin mode. Use a stable loopback port via `BONSAI_PORT` for staging. Omitting it requests an ephemeral port. Keep the zone and labels consistent with the reference reader.

- Confirm readiness with an authorized fresh `/data` response and an unauthenticated 403. Binding alone does not verify database readability. An occupied port must fail without starting a second service.
- Send SIGTERM or SIGINT to the isolated process for graceful shutdown. Wait for exit before replacing it. On regression, start the previous package with its matching policy on the same isolated port, then repeat both checks.
- The Release fixture test pauses only its child process, changes the fixture, resumes it and verifies a fresh read. It checks for less than 64 MiB of resident memory growth over 100 requests after warmup. This is a smoke test. Verify physical sleep and wake, sustained resource use and login behavior separately before release.

See [managed origin tools](OPERATIONS.md) for offline job preparation, local health monitoring and configuration restoration. Their optional health signal is independent of the diagnostics console.

## Local request diagnostics

Diagnostics are off by default. For a private, foreground session set `BONSAI_DIAGNOSTICS=1` when starting `Shadow origin` with its access file. Type `diagnostics` and press Return on that process's console to print a JSON array. Keep the terminal private and avoid redirecting its output. Anyone with access to that console or its scrollback can see timing metadata.

The origin keeps the last 256 completed inventory reads in memory, oldest first. Restarting clears them. There is no log file, HTTP diagnostics endpoint or automatic output. A blocked or disconnected output pipe does not stop HTTP reads. The menu, local preview and comparison mode do not collect diagnostics.

Only authorized GET and HEAD requests to `/` and `/data` produce entries, including failures. Each records request start in Unix milliseconds (`startedAtMs`), elapsed handler time before sending the reply (`durationMs`), response status, client, trigger and optional build. No raw headers, addresses, identities, query strings or inventory are retained in the history.

Hints are untrusted and never authorize access. `X-Bonsai-Client` accepts `ios` or `web`. `X-Bonsai-Trigger` accepts `pull` for either client, `toolbar` for iOS or `automatic` for web. Missing or unsupported values become `unknown`. `X-Bonsai-Build` accepts an iOS build number from 1 through 9999 without leading zeros. Other builds are omitted. Existing clients may send no hints. A request alone cannot establish a particular gesture.

## Verify alongside Node

```sh
npm run setup:periphery
npm run check
npm run check:swift
```

The full native check builds and verifies the Mac app, runs package and iOS tests, scans both clients together and compares synthetic SQLite fixtures with Node. For just the Mac build, service tests and synthetic comparisons run `npm run check:mac`. Tests use temporary directories and OS-assigned loopback ports. They cover the menu watcher, shutdown, history, aliases, tags, optional thread metadata, scheduling, fresh reads, HTTP protections and synthetic signed assertions. The iOS checks require XcodeGen and an installed iPhone simulator.

For an optional, private comparison on the Codex Mac, run the following after building.

```sh
node mac/compare.js --private
```

This uses the existing Node reader directly without contacting a server. Both readers receive the same clock, zone and optional labels. The Swift payload travels over an inherited pipe. The runner compares all fields and array order, ignoring JSON object key order. It rereads the Node inventory and the original labels file to detect changed input. If either differs, discard the sample. These checks cannot detect a change that reverses between reads. Only totals and mismatch counts are printed. A read error, changing source or difference exits nonzero. No snapshots are written. Never redirect raw inventory into repository files or CI.

### Observing a real schedule change

After explicit approval, build the Release binary with `npm run check:mac`. From the repository root, set an absolute `CODEX_HOME` and the reference service's `BONSAI_ZONE` and `BONSAI_LABELS` if configured. Run `node mac/observe.js --private 45 180` for up to 45 samples spaced three minutes apart. Use 3–120 attempts and 1–600 seconds between attempts. Keep the checkout and build unchanged during the observation.

The observer compares the Release reader to Node. It requires three or more stable matches spanning a change to a common task's displayed next or last run time. A clock tick alone cannot pass. Between reads it retains opaque task keys and those times in memory. It discards changing inputs and stops on a difference or unavailable input. The output contains only aggregate counts and a change flag. A nonzero exit requires investigation or a new observation window. Do not trigger a task for evidence or put private results in CI, Git or PRs. CI exercises the comparison logic with isolated fixtures only.

### Fixture recovery rehearsal

Run `npm run check:mac` to repeat the following on disposable databases and loopback processes. No personal account or real keys are needed.

1. Verify the same ordered inventory and history on both readers before and after a WAL transaction commits. Include tied names and timestamps, daylight saving changes and optional metadata. Reject changed labels and source data. Prove a deliberate ordering difference is detected.
2. Exercise an exclusive lock and a missing required column. Expect a generic 503 and a successful fresh read after release or repair without restarting Swift. Check that replacing the database or WAL restores file monitoring.
3. Start the authenticated fixture origin. Verify GET and HEAD access and denials across the four inventory and web routes. Restart on the same port with overlapping fixture keys, then retire the old key and verify its identity is rejected. Restore the original policy, restart again and verify the reverse. This exercises local recovery only.

**Closed WAL databases.** When both WAL support files are absent and there is no rollback journal, Swift can query a checkpointed database up to 64 MiB using a temporary, read-only SQLite image in process memory. The image includes the full database while the query runs. The reader selects only the usual metadata, changes journal format bytes only on the detached image and saves no copy. A partial sidecar pair, an oversized cold inventory, a new writer or changed file metadata during the read makes the sample unavailable. Normal active databases continue using SQLite read transactions.
Rollback-format files continue through GRDB, including those with inactive journals. For a closed optional WAL thread database larger than 64 MiB, a read-only [SQLite file adapter](Sources/ColdSQLite/ColdSQLite.c) uses SQLite’s Unix shared locks and reads pages on demand. It translates WAL header bytes in the read buffer, denies auxiliary opens and writes, disables mapping and limits cumulative reads to 64 MiB per connection. The page cache target is 2 MiB. The query looks up only the requested thread IDs. An over-budget scan, unstable file or failed optional lookup discards all thread folders for that read. The primary inventory limit stays unchanged.

The Node reference connection can create WAL support files even in read-only mode. Keep private cold comparisons disabled. The fixture suite takes the reference before closing the writer, verifies ordered tasks, unchanged source bytes and absent sidecars, then restarts the writer and verifies fresh reads. A skipped private sample provides no parity evidence.

## Authenticated origin and cutover criteria

The [private pilot](../docs/read-only-mvp.md#private-phone-pilot) remains separate. Only the command-line `origin` mode accepts authenticated traffic, still bound to loopback. It requires `BONSAI_ACCESS` to point to a private absolute JSON file. Set the exact application `host`, HTTPS team `issuer`, application `audience` and `owner` email. Choose either automatic verification keys or offline `publicKeys` mapping key IDs to base64 DER PKCS#1 RSA public keys. No private signing key belongs here. Never commit the file. Local `serve` rejects this setting.

Every origin request requires the expected host and a valid RS256 `Cf-Access-Jwt-Assertion` with matching issuer, audience array and owner, unexpired lifetime and valid issuance and not-before times when present. Unrecognized keys fail closed. Before binding, the origin checks policy fields and requires a valid key set. Offline pins are loaded once, make no network requests and require a policy update and restart to change. The staging launcher uses this mode for its isolated Node fallback.

### Automatic verification keys

Set `"keySource": "cloudflare"` in the private policy and omit `publicKeys`. Swift fetches only the configured team's HTTPS `/cdn-cgi/access/certs` endpoint. It rejects redirects and oversized responses, requires distinct RS256 signing IDs with matching RSA certificates, and replaces the whole set in memory. No token or private inventory is sent. Startup fails before binding if the first fetch fails.

The service checks once per minute and on requests for a refresh due every six hours. An unknown key ID can trigger one extra fetch per minute across all clients. Concurrent lookups share one fetch. On error, retries wait at least a minute. Previously validated keys remain usable for less than 24 hours from the start of their last successful fetch, including sleep. After that, authorization fails until recovery. Restarting requires a fresh fetch. The macOS unified log records generic failures and recovery under subsystem `Bonsai`, category `Access`.

Tests generate temporary certificates and signed assertions. Earlier staging verified owner access with offline pins. Live provider rotation remains untested. See the [rollout procedure](CUTOVER.md).

Before any switch, require all of the following.

1. Repeat zero-difference private comparisons with the intended labels and zone across scheduled runs, sleep and wake. Confirm status, history, freshness and memory use with a live WAL.
2. Verify the trusted signing keys and rotation procedure privately. In an explicitly authorized staging environment, confirm edge owner policy, signed-out login, rejection of direct and expired requests for every resource, and a successful owner session on Safari and the native phone app.
3. Check restart and login behavior for the managed origin. Record any explicitly accepted deferrals. Verify the menu app separately before distributing it. Confirm failure recovery and that no private data reaches diagnostics. Keep a tested copy of the existing Node origin and its routing for rollback.
4. Obtain explicit approval for routing changes. Only the authenticated origin is eligible. Restore Node immediately on access, parity or availability regressions. Never point a tunnel at the menu app or local preview.

### Owner-only run reports

The authenticated Swift origin supports two additional uncached GET requests. The unauthenticated loopback preview, web snapshot and inventory never include these fields.

- `/audit` returns up to 80 recent records linked by opaque schedule and run keys. It projects only the structured opening block from the first matching scheduled turn. The reader limits each rollout to 24 MiB and the total to 64 MiB per request. An unavailable original can have a separate, unverified Codex inbox summary. No conversation history or report cache is served.
- `/prompt/<schedule key>` reads one current prompt on demand, limited to 32 KiB. An unknown key, missing prompt or oversized prompt returns 404. Reading instructions does not grant their permissions.

These endpoints require the existing owner policy and bypass inventory diagnostics. Reports have no new persistence or retention. Loss of these reads leaves the original metadata contract unchanged.
