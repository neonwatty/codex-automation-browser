import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import {
  createReadStream,
  mkdirSync,
  writeFileSync,
  existsSync,
  readFileSync,
  statSync,
  truncateSync,
} from "node:fs";
import { join } from "node:path";
import { DatabaseSync } from "node:sqlite";
import test from "node:test";
import { readLocal } from "../reader/local.js";
import { fixture, serve, syntheticPolicy } from "./fixtures.js";

async function digest(path) {
  const hash = createHash("sha256");
  for await (const chunk of createReadStream(path)) hash.update(chunk);
  return hash.digest("hex");
}

test("oversized closed thread database retains indexed groups without writes", async (t) => {
  const { home, env } = fixture(t);
  const path = join(home, "state_5.sqlite");
  const writer = new DatabaseSync(path);
  writer.exec(`
    PRAGMA page_size=4096;
    CREATE TABLE padding(value BLOB);
    INSERT INTO padding VALUES(zeroblob(68157440));
    CREATE TABLE threads(id TEXT PRIMARY KEY, cwd TEXT);
    PRAGMA journal_mode=WAL;
    INSERT INTO threads VALUES ('secret-chat','/secret/Orchard');
  `);
  const reference = () =>
    readLocal({
      home,
      zone: env.BONSAI_ZONE,
      labels: JSON.parse(readFileSync(env.BONSAI_LABELS)),
    }).tasks;
  const expected = reference();
  assert.ok(
    expected.some((task) => task.groupSource === "Conversation folder"),
  );
  writer.close();
  assert.ok(statSync(path).size > 64 * 1024 * 1024);
  const pristine = () => {
    for (const suffix of ["-wal", "-shm", "-journal"])
      assert.equal(existsSync(path + suffix), false);
  };
  pristine();
  const before = await digest(path);
  const policy = syntheticPolicy(home);
  const get = await serve(t, { ...env, BONSAI_ACCESS: policy.file }, "origin");
  const tasks = async () => {
    const result = await get("/data", policy.identity());
    assert.equal(result.status, 200);
    return JSON.parse(result.body).tasks;
  };
  assert.deepEqual(await tasks(), expected);
  pristine();
  assert.equal(await digest(path), before);
  const active = new DatabaseSync(path);
  active.exec("UPDATE threads SET cwd='/secret/Changed'");
  const changed = reference();
  assert.notDeepEqual(changed, expected);
  assert.deepEqual(await tasks(), changed);
  active.close();
  assert.deepEqual(await tasks(), changed);
  pristine();

  installOverBudgetScan(path, home);
  pristine();
  const fallback = await tasks();
  assert.ok(
    fallback.some((task) => task.groupSource === "No folder available"),
  );
  assert.ok(
    !fallback.some((task) => task.groupSource === "Conversation folder"),
  );
  pristine();
});

function installOverBudgetScan(path, home) {
  // A scan over budget must discard even the folders already found.
  const scan = new DatabaseSync(path);
  scan.exec(`
    DROP TABLE padding;
    DROP TABLE threads;
    CREATE TABLE threads(id TEXT, cwd TEXT, payload BLOB);
    INSERT INTO threads VALUES ('secret-chat','/secret/Changed',NULL);
    WITH RECURSIVE n(i) AS (VALUES(1) UNION ALL SELECT i+1 FROM n WHERE i<18000)
      INSERT INTO threads SELECT 'unused', NULL, zeroblob(3500) FROM n;
  `);
  scan.close();
  const inventory = new DatabaseSync(join(home, "sqlite", "codex.db"));
  inventory.exec(`
    UPDATE automations SET kind='heartbeat',target_thread_id='missing' WHERE id='secret-c';
  `);
  inventory.close();
}

test("inactive rollback journals keep their normal read-only grouping", async (t) => {
  const { home, env } = fixture(t);
  const path = join(home, "state_5.sqlite");
  const policy = syntheticPolicy(home);
  const get = await serve(t, { ...env, BONSAI_ACCESS: policy.file }, "origin");
  for (const mode of ["PERSIST", "TRUNCATE"]) {
    const writer = new DatabaseSync(path);
    writer.exec(`
      PRAGMA journal_mode=${mode};
      CREATE TABLE IF NOT EXISTS threads(id TEXT PRIMARY KEY,cwd TEXT);
      INSERT OR REPLACE INTO threads VALUES ('secret-chat','/secret/${mode}');
    `);
    writer.close();
    truncateSync(path, 65 * 1024 * 1024);
    assert.ok(existsSync(path + "-journal"));
    const expected = readLocal({
      home,
      zone: env.BONSAI_ZONE,
      labels: JSON.parse(readFileSync(env.BONSAI_LABELS)),
    }).tasks;
    assert.ok(expected.some((task) => task.repo === mode));
    const before = await digest(path + "-journal");
    const result = await get("/data", policy.identity());
    assert.equal(result.status, 200);
    assert.deepEqual(JSON.parse(result.body).tasks, expected);
    assert.equal(await digest(path + "-journal"), before);
  }
});

function originalResponse(rollout, thread) {
  const message = `Execution — Completed
Outcome — Informational
Finding — Resolved
Summary — Reviewed changes
Evidence — Checks passed
Recommended action — None
Confidence — High
Action taken — Reviewed
Suggested automation — None
Human action required — No
Action owner — None

Unrelated details`;
  writeFileSync(
    rollout,
    [
      {
        type: "session_meta",
        payload: { id: thread, thread_source: "automation" },
      },
      {
        type: "event_msg",
        payload: {
          type: "task_started",
          started_at: 500,
          turn_id: "one",
          turn_attribution: {
            turn_id: "one",
            turn_trigger: "automation_cron_scheduled",
          },
        },
      },
      {
        type: "event_msg",
        payload: {
          type: "task_complete",
          turn_id: "one",
          last_agent_message: message,
        },
      },
    ]
      .map((item) => JSON.stringify(item) + "\n")
      .join(""),
  );
}

test("closed oversized thread index retains the original scheduled outcome", async (t) => {
  const { home, file, env } = fixture(t);
  const thread = "00000000-0000-4000-8000-000000000001";
  const runs = new DatabaseSync(file);
  runs
    .prepare(
      "UPDATE automation_runs SET thread_id=?,created_at=500000 WHERE thread_id='secret-2'",
    )
    .run(thread);
  runs.close();
  const path = join(home, "state_5.sqlite");
  const writer = new DatabaseSync(path);
  writer.exec(`
    CREATE TABLE padding(value BLOB);
    INSERT INTO padding VALUES(zeroblob(68157440));
    CREATE TABLE threads(id TEXT PRIMARY KEY, rollout_path TEXT);
    PRAGMA journal_mode=WAL;
  `);
  const folder = join(home, "archived_sessions");
  mkdirSync(folder);
  const rollout = join(folder, "rollout-test-" + thread + ".jsonl");
  writer.prepare("INSERT INTO threads VALUES(?,?)").run(thread, rollout);
  writer.close();
  originalResponse(rollout, thread);
  const policy = syntheticPolicy(home);
  const get = await serve(t, { ...env, BONSAI_ACCESS: policy.file }, "origin");
  const response = await get("/audit", policy.identity());
  const [report] = JSON.parse(response.body);
  assert.equal(report.original?.summary, "Reviewed changes");
  assert.equal(report.inboxSummary, undefined);
  assert.doesNotMatch(response.body, /Unrelated details/);
  for (const suffix of ["-wal", "-shm", "-journal"])
    assert.equal(existsSync(path + suffix), false);
});
