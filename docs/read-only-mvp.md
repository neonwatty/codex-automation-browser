# Read-only MVP

**Goal** — On a phone or desktop, answer three questions quickly. What will run next for a project? What is paused or missing its next time? What happened on the last recorded run?

## Scope and acceptance criteria

| View       | What should be possible                                                                                                                                                                                     |
| ---------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Projects   | Start in a searchable directory. See the next planned start, scheduled and paused counts, and warnings for active tasks without a next run. Include paused-only groups.                                     |
| Types      | Start across all projects. Search workflow labels and open one to see scheduled and paused automations grouped by project. Frequency filters stay in Types.                                                 |
| Tasks      | Browse all projects or one project. Search by name, workflow or schedule. Switch between active, paused and all tasks. Apply workflow and frequency filters in a sheet. Cancel leaves prior choices intact. |
| Automation | Show status, schedule, next run and the latest available result first. Open history or advanced details for more information. Keep the return path when switching tabs.                                     |
| Agenda     | Swipe or use buttons to browse weeks. Show recorded entries and the next planned start only. Never generate future repeats from a recurrence rule.                                                          |
| Results    | Show titles, times and inbox status. Explain missing history. An archived record says nothing conclusive about job success.                                                                                 |

The first release covers Codex only. Creating, pausing, resuming, editing, running and deleting automations belong to a separate write-back project. GitHub, Dependabot and Sentry labels describe work identified by local tags or inferred from names. Connecting event sources, sending notifications and triggering actions are separate decisions.

## From a snapshot to live data

The demo and local mode use the same browser code. Only the source passed to the HTTP server changes. A request for the live page builds a fresh in-memory view. The reader opens each SQLite file read-only with query-only mode, uses short read transactions and closes the connections before returning the page. The browser filters that page locally. There is no second database, file watcher, hosted service or synchronization queue.

1. Use `sqlite/codex.db` under the Codex home directory for inventory and runs. Read `automations` and `automation_runs` together. Match runs by automation ID and sort newest first. Omit orphan records. Local automation TOML files can help check inventory parity during development. They are outside the serving path.
2. Use the automation working folder when present. For conversation follow-ups, look up just the target thread's working folder in `state_5.sqlite`. The two databases can change independently. A missing thread or unavailable metadata leaves a task in **Unassigned**. Tasks with several folders appear once in **Multiple folders**.
3. Group by the last folder component. This keeps parent paths out of the folder field and can combine worktrees or unrelated directories with the same name. Advanced details identifies the source. Treat group names as navigation aids, not repository identities.
4. Treat paused status as authoritative. An active task needs a concrete `next_run_at` to count as scheduled. A nominal target alone earns **No next run**. This can include completed one-time tasks. Keep the target and planned start separate. Use the Mac's time zone for timestamps. Label unfamiliar recurrences **Custom**.
5. Live history includes the title, timestamp and inbox status. Never select inbox summaries, prompts, messages, transcripts or credentials. Keep raw automation and thread IDs on the server. The client uses opaque keys to keep the same automation and run selected as lists change. Titles and task names may contain sensitive text.
6. Stamp each page with the Mac's read time and disable HTTP caching. A failed inventory read returns an error without database details. An empty successful read shows an empty directory. There is no fallback to demo data.

## Refresh behavior

Live mode fetches a fresh view from `/data` every 60 seconds while visible, when returning to the tab or when the network comes back. Tap the update time to request a refresh. The browser defers updates during typing or sheet interactions. It keeps the open tab, filters, selected project, agenda date and surviving detail pages in memory. If the project disappears, it returns to Projects. A full page load always starts in Projects.

On refresh failure, retain the previous view with a retry notice. If the access session expires, offer to reload for sign-in. The browser does not persist the inventory to local storage.

## Private phone pilot

The public repository contains no tunnel credentials, owner identity or personal labels. The standalone development server has no authentication. Keep its port local.

The private deployment runs a separate loopback HTTP handler behind an authenticated tunnel. Require Google sign-in for the designated owner at the edge. The origin verifies the hostname and signed Access identity including issuer, audience, expiry and owner email before serving **any** resource, including `/data`. Verify signed-out requests reach the login screen and direct requests without an identity are rejected. Follow [Cloudflare's JWT validation guidance](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/authorization-cookie/validating-json/).

The authenticated handler calls `preview(() => readLocal({ labels }))`. Optional server-side labels contain `aliases` keyed by folder basename, `tags` keyed by opaque automation key and `icons` keyed by display name. Only the current display values and icon map are rendered. Keep the mapping private. Changes in Codex still control inventory, run history and status. New tasks use name-based tags unless a local tag exists. Check the grouping and tag sources in Advanced details.

Before updating a deployment, test the new build with its read-only source, verify the metadata-only response and retain a rollback copy outside the repo. Confirm the signed-in phone layout, foreground refresh, filters and history. The Mac and tunnel must stay online.

## Remaining validation

Check iPhone Safari with large text, reduced motion and VoiceOver on a physical device. Observe refresh after a normal scheduled run and Mac sleep. Check the reader after Codex upgrades. Local tables are an observed implementation detail. An incompatible schema should never cause a migration, repair or write attempt.
