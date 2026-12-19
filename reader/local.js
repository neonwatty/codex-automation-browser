import { createHash } from "node:crypto";
import { DatabaseSync } from "node:sqlite";
import { basename, join } from "node:path";
import { homedir } from "node:os";
import { schedule, workflows } from "./schedule.js";

function key(value) {
  return createHash("sha256").update(value).digest("hex");
}

function query(path, read) {
  const db = new DatabaseSync(path, { readOnly: true });
  try {
    db.exec("PRAGMA query_only=ON; PRAGMA busy_timeout=250; BEGIN");
    return read(db);
  } finally {
    db.close();
  }
}

function inventory(home) {
  return query(join(home, "sqlite", "codex.db"), (db) => ({
    tasks: db
      .prepare(
        "SELECT id,name,kind,status,cwds,target_thread_id,rrule,model,next_run_at,next_run_nominal_at,last_run_at FROM automations ORDER BY name,id",
      )
      .all(),
    runs: db
      .prepare(
        "SELECT automation_id,thread_id,created_at,status,inbox_title FROM automation_runs ORDER BY created_at DESC,thread_id",
      )
      .all(),
  }));
}

function threadFolders(home, tasks) {
  const ids = tasks
    .filter((t) => t.kind === "heartbeat" && t.target_thread_id)
    .map((t) => t.target_thread_id);
  if (!ids.length) return new Map();
  try {
    return query(join(home, "state_5.sqlite"), (db) => {
      const statement = db.prepare("SELECT cwd FROM threads WHERE id=?");
      return new Map(ids.map((id) => [id, statement.get(id)?.cwd]));
    });
  } catch {
    // Thread metadata is optional. Retain every automation without guessing its project.
    return new Map();
  }
}

function group(row, folders, aliases) {
  const paths = JSON.parse(row.cwds ?? "[]");
  if (!Array.isArray(paths)) throw new Error("Unsupported working directories");
  if (paths.length > 1)
    return {
      project: "Multiple folders",
      groupSource: "More than one working folder",
      repo: "",
    };
  const folder = paths[0] || folders.get(row.target_thread_id);
  const repo = folder ? basename(folder) : "";
  const alias = repo && Object.hasOwn(aliases, repo) ? aliases[repo] : null;
  return {
    project: alias || repo || "Unassigned",
    repo: alias ? "" : repo,
    groupSource: alias
      ? "Local folder alias"
      : !repo
        ? "No folder available"
        : paths[0]
          ? "Automation folder"
          : "Conversation folder",
  };
}

function clock(zone) {
  const format = new Intl.DateTimeFormat("sv-SE", {
    timeZone: zone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  });
  return (time) => (time == null ? "" : format.format(time));
}

function histories(runs, stamp) {
  const records = new Map();
  for (const row of runs) {
    const items = records.get(row.automation_id) ?? [];
    const status = row.status.toLowerCase().replaceAll("_", " ");
    items.push({
      time: stamp(row.created_at),
      title: row.inbox_title ?? "",
      status: status[0].toUpperCase() + status.slice(1),
      key: key(row.thread_id),
    });
    records.set(row.automation_id, items);
  }
  return records;
}

function projectTask(row, i, { folders, records, stamp, labels }) {
  if (!["ACTIVE", "PAUSED"].includes(row.status))
    throw new Error("Unknown automation status");
  const paused = row.status === "PAUSED";
  const start = paused ? "" : stamp(row.next_run_at);
  const id = key(row.id);
  const assigned = labels.tags?.[id];
  return {
    key: id,
    index: i,
    name: row.name,
    ...group(row, folders, labels.aliases ?? {}),
    ...schedule(row.rrule),
    workflows: assigned ?? workflows(row.name),
    workflowSource: assigned ? "Local tags" : "Task name",
    status: paused ? "Paused" : start ? "Scheduled" : "No next run",
    mode:
      row.kind === "heartbeat"
        ? "Follow-up"
        : row.kind === "cron"
          ? "Standalone"
          : "Other",
    lastRun: stamp(row.last_run_at),
    nextRun: start,
    nominalTarget: start ? stamp(row.next_run_nominal_at) : "",
    runs: records.get(row.id) ?? [],
    model: row.model ?? "",
    note: "",
  };
}

export function readLocal({
  home = process.env.CODEX_HOME || join(homedir(), ".codex"),
  zone = Intl.DateTimeFormat().resolvedOptions().timeZone,
  labels = {},
  now = Date.now(),
} = {}) {
  const { tasks, runs } = inventory(home);
  const stamp = clock(zone);
  const context = {
    labels,
    stamp,
    folders: threadFolders(home, tasks),
    records: histories(runs, stamp),
  };
  const timestamp = stamp(now);
  return {
    live: true,
    today: timestamp.slice(0, 10),
    zone,
    label: "Read " + timestamp + " · " + zone,
    icons: labels.icons ?? {},
    tasks: tasks.map((row, i) => projectTask(row, i, context)),
  };
}
