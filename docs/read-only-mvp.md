# Read-only MVP

**Goal** — On a phone or desktop, answer three questions quickly. What will run next for a project? What is paused or missing its next time? What happened on the last recorded run?

## Scope and acceptance criteria

| View       | What should be possible                                                                                                                                                                                     |
| ---------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Projects   | Start in a searchable directory. See the next planned start, scheduled and paused counts, and warnings for active tasks without a next run. Include paused-only groups.                                     |
| Tasks      | Browse all projects or one project. Search by name, workflow or schedule. Switch between active, paused and all tasks. Apply workflow and frequency filters in a sheet. Cancel leaves prior choices intact. |
| Automation | Show status, schedule, next run and the latest available result first. Open history or advanced details for more information. Keep the return path when switching tabs.                                     |
| Agenda     | Swipe or use buttons to browse weeks. Show recorded entries and the next planned start only. Never generate future repeats from a recurrence rule.                                                          |
| Results    | Open saved inbox summaries, surface the recorded status, and explain missing history. An archived record says nothing conclusive about job success.                                                         |

The first release covers Codex only. Creating, pausing, resuming, editing, running and deleting automations belong to a separate write-back project. GitHub, Dependabot and Sentry labels describe work inferred from names. Connecting event sources, sending notifications and triggering actions are separate decisions.

## From a snapshot to live data

The demo and local mode use the same browser code. Only the source passed to the HTTP server changes. A request for the live page builds a fresh in-memory view. The reader opens each SQLite file read-only with query-only mode, uses short read transactions and closes the connections before returning the page. The browser filters that page locally. There is no second database, file watcher, hosted service or synchronization queue.

1. Use `sqlite/codex.db` under the Codex home directory for inventory and runs. Read `automations` and `automation_runs` together. Match runs by automation ID and sort newest first. Omit orphan records. Local automation TOML files can help check inventory parity during development. They are outside the serving path.
2. Use the automation working folder when present. For conversation follow-ups, look up just the target thread's working folder in `state_5.sqlite`. The two databases can change independently. A missing thread or unavailable metadata leaves a task in **Unassigned**. Tasks with several folders appear once in **Multiple folders**.
3. Group by the last folder component. This keeps parent paths out of the folder field and can combine worktrees or unrelated directories with the same name. Advanced details identifies the source. Treat group names as navigation aids, not repository identities.
4. Treat paused status as authoritative. An active task needs a concrete `next_run_at` to count as scheduled. A nominal target alone earns **No next run**. This can include completed one-time tasks. Keep the target and planned start separate. Use the Mac's time zone for timestamps. Label unfamiliar recurrences **Custom**.
5. Return only presentation fields. Never select prompts, messages, transcripts or credentials. Keep raw automation and thread IDs on the server. Inbox titles, summaries and task names are free text and may themselves contain sensitive information. Live mode omits the demo's instruction summaries.
6. Stamp each page with its read time and disable HTTP caching. Reload explicitly for new data. A failed inventory read returns an error without database details. An empty successful read shows an empty directory. No demo fallback.

## Rollout

- **Local prototype, implemented.** Verify counts against Codex, compare several project assignments and inspect the actual start alongside the target. The automated suite uses temporary SQLite fixtures and fictional tasks. Exercise the real reader manually on the owning Mac only.
- **Before phone access.** Check recent, paused, one-time, multi-folder and unassigned tasks against the desktop app. Observe an ordinary scheduled run and verify the next reload without restarting. Check behavior after a Codex upgrade, Mac sleep and a locked database. Decide whether phone access should include full inbox summaries. Default to minimizing what leaves the Mac.
- **Private phone pilot, pending.** Keep the snapshot route until a separate authenticated origin is ready. Verify the owner-only Cloudflare Access policy, validate identity at the origin and test denied requests before serving personal data. Verify iPhone Safari layout, VoiceOver, large text, reduced motion, back navigation, sheet cancellation and week swipes. Keep a rollback to the snapshot.
- **After the pilot.** Decide whether to preserve filters on refresh, refresh on foreground, support project aliases or fetch older history on demand. Measure page size and read latency before adding persistence. A Mac companion is optional if launch at login or a menu bar control becomes useful.

The local tables are an observed implementation detail. Retest after Codex updates. An incompatible schema should never cause database migration, repair or a write attempt.
