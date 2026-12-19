# Codex Automation Browser

A mobile-first, read-only prototype for exploring scheduled Codex work. It opens on a project directory and keeps the selected project and filters when switching between Tasks, Agenda and Results.

## Run the demo

Use Node.js 22 or later.

```sh
npm ci
npm test
npm start
```

Open [the local preview](http://127.0.0.1:4318). Set the PORT environment variable to choose a different port.

## Try it

- Open Orchard, choose Filters, then Dependabot. The matching automation is paused.
- Open the task and switch to Agenda. Swipe the week strip or use the arrows. Return to Projects to find your place.
- Try a filter, then pull down on the sheet header to cancel. The visible Cancel button works too.
- Visit Results for run summaries. An empty log can mean no history was available.

## Scope

The demo contains fictional data, uses Phoenix time and treats December 19, 2026 as the snapshot date. Calendar repeats are illustrative estimates. Workflow tags describe what tasks do. They do not indicate a connected event source.

The demo binds to loopback and loads its icons locally. It does not read Codex files, require an account, modify schedules or include a remote access service. Keep personal snapshots, run logs, access credentials and tunnel configuration outside this repository.

The production data source, write-back behavior and MVP scope are still open design questions.
