import test from "node:test";
import assert from "node:assert/strict";
import {
  existsSync,
  mkdirSync,
  mkdtempSync,
  rmSync,
  readFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { DatabaseSync } from "node:sqlite";
import { readLocal } from "./local.js";
import { schedule, workflows } from "./schedule.js";

function folder(t) {
  const home = mkdtempSync(join(tmpdir(), "codex-browser-test-"));
  t.after(() => rmSync(home, { recursive: true, force: true }));
  mkdirSync(join(home, "sqlite"));
  return { home, zone: "UTC", now: 0 };
}

function execute(file, sql) {
  const db = new DatabaseSync(file);
  try {
    db.exec(sql);
  } finally {
    db.close();
  }
}

function fixture(t) {
  const options = folder(t);
  const file = join(options.home, "sqlite", "codex.db");
  execute(
    file,
    String.raw`
 CREATE TABLE automations(id,name,kind,status,cwds,target_thread_id,rrule,model,next_run_at,next_run_nominal_at,last_run_at,prompt);
 CREATE TABLE automation_runs(automation_id,created_at,status,inbox_title,inbox_summary);
 INSERT INTO automations VALUES
 ('private-a','A Dependabot PR','cron','ACTIVE','["/private/path/demo"]',NULL,'FREQ=DAILY','model',60000,0,0,'private prompt'),
 ('private-b','B','heartbeat','PAUSED','[]','private-thread','FREQ=MINUTELY',NULL,60000,60000,NULL,'private prompt'),
 ('private-c','C','cron','ACTIVE','[]',NULL,'FREQ=YEARLY;COUNT=1',NULL,NULL,30000,NULL,'private prompt');
 INSERT INTO automation_runs VALUES
 ('private-a',0,'ARCHIVED',NULL,NULL),
 ('private-a',60000,'PENDING_REVIEW','Result','Details'),
 ('private-z',90000,'ACCEPTED','orphan',NULL);
 `,
  );
  return { options, file };
}

test("reads fresh rows without changing the database or exposing internal fields", (t) => {
  const { options, file } = fixture(t);
  const before = readFileSync(file);
  const first = readLocal(options);
  assert.deepEqual(readFileSync(file), before);
  assert.equal(first.today, "1970-01-01");
  assert.doesNotMatch(JSON.stringify(first), /private|orphan/);
  const [a, b, c] = first.tasks;
  assert.equal(a.project, "demo");
  assert.deepEqual(a.workflows, ["Dependabot", "PRs & CI"]);
  assert.equal(a.nextRun, "1970-01-01 00:01");
  assert.equal(a.nominalTarget, "1970-01-01 00:00");
  assert.equal(a.runs.length, 2);
  assert.deepEqual(a.runs[0], {
    time: "1970-01-01 00:01",
    title: "Result",
    status: "Pending review",
    summary: "Details",
  });
  assert.equal(b.project, "Unassigned");
  assert.equal(b.mode, "Follow-up");
  assert.equal(b.status, "Paused");
  assert.equal(b.nextRun, "");
  assert.equal(c.status, "No next run");
  assert.equal(c.nextRun, "");
  execute(file, "UPDATE automations SET status='PAUSED' WHERE id='private-a'");
  assert.equal(readLocal(options).tasks[0].status, "Paused");
});

test("uses only thread folder metadata and tolerates a missing or changed state schema", (t) => {
  const { options } = fixture(t);
  const state = join(options.home, "state_5.sqlite");
  execute(
    state,
    "CREATE TABLE threads(id,cwd); INSERT INTO threads VALUES ('private-thread','/private/project')",
  );
  const task = readLocal(options).tasks[1];
  assert.equal(task.project, "project");
  assert.equal(task.groupSource, "Conversation folder");
  execute(state, "DROP TABLE threads");
  assert.equal(readLocal(options).tasks[1].project, "Unassigned");
});

test("a missing database stays missing and a changed schema fails explicitly", (t) => {
  const options = folder(t);
  const file = join(options.home, "sqlite", "codex.db");
  assert.throws(() => readLocal(options));
  assert.ok(!existsSync(file));
  execute(file, "CREATE TABLE automations(id)");
  assert.throws(() => readLocal(options), /no such column/i);
});

test("projects timestamps into the configured zone across a date boundary", (t) => {
  const { options } = fixture(t);
  const snapshot = readLocal({ ...options, zone: "America/Phoenix" });
  assert.equal(snapshot.today, "1969-12-31");
  assert.equal(snapshot.tasks[0].nextRun, "1969-12-31 17:01");
});

test("recognizes simple cadence rules without extrapolating complex recurrences", () => {
  assert.equal(schedule("FREQ=YEARLY;COUNT=1").frequency, "One-time");
  assert.equal(
    schedule("FREQ=MINUTELY;INTERVAL=5").schedule,
    "Every 5 minutes",
  );
  assert.equal(
    schedule("RRULE:FREQ=WEEKLY;BYDAY=MO,FR;BYHOUR=5;BYMINUTE=0").schedule,
    "Mon, Fri · 05:00",
  );
  assert.equal(schedule("FREQ=DAILY;BYMONTHDAY=1").frequency, "Custom");
  assert.equal(schedule("FREQ=HOURLY;INTERVAL=0").frequency, "Custom");
  assert.deepEqual(workflows("Sentry issues"), ["Sentry", "Issues"]);
});
