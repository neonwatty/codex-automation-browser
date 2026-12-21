import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { once } from "node:events";
import { rmSync, existsSync, readFileSync, writeFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import test from "node:test";
import { readLocal } from "../reader/local.js";
import { compare } from "./compare.js";
import { binary, fixture, serve, syntheticPolicy } from "./fixtures.js";

const timeout = 30000;

test(
  "discard unstable inputs and detect changed array order",
  { timeout },
  (t) => {
    const { file, env } = fixture(t);
    const labels = readFileSync(env.BONSAI_LABELS);
    assert.throws(
      () =>
        compare(env, (options) => {
          const value = readLocal(options);
          writeFileSync(env.BONSAI_LABELS, "{}");
          return value;
        }),
      /Source changed/,
    );
    writeFileSync(env.BONSAI_LABELS, labels);
    assert.throws(
      () =>
        compare(env, (options) => {
          const value = readLocal(options);
          const db = new DatabaseSync(file);
          db.exec("UPDATE automations SET name='Changed' WHERE id='secret-a'");
          db.close();
          return value;
        }),
      /Source changed/,
    );
    const reordered = compare(env, (options) => {
      const value = readLocal(options);
      value.tasks.reverse();
      return value;
    });
    assert.ok(reordered.mismatches > 0);
  },
);

test(
  "origin reads a stable closed WAL and follows the live writer",
  { timeout },
  async (t) => {
    const { file, env, home } = fixture(t);
    const expected = readLocal({
      home,
      zone: env.BONSAI_ZONE,
      labels: JSON.parse(readFileSync(env.BONSAI_LABELS)),
    });
    const writer = new DatabaseSync(file);
    writer.exec("PRAGMA journal_mode=WAL; SELECT count(*) FROM automations");
    writer.close();
    const sidecars = ["-wal", "-shm", "-journal"];
    const pristine = () => {
      for (const suffix of sidecars)
        assert.equal(existsSync(file + suffix), false);
    };
    pristine();
    assert.throws(() => compare(env), /WAL files unavailable/);
    pristine();
    const policy = syntheticPolicy(home);
    const get = await serve(
      t,
      { ...env, BONSAI_ACCESS: policy.file },
      "origin",
    );
    const headers = policy.identity();
    const original = readFileSync(file);
    const cold = await get("/data", headers);
    assert.equal(cold.status, 200);
    assert.deepEqual(JSON.parse(cold.body).tasks, expected.tasks);
    assert.deepEqual(readFileSync(file), original);
    pristine();
    for (const suffix of sidecars) {
      writeFileSync(file + suffix, "incomplete", { flag: "wx" });
      assert.equal((await get("/data", headers)).status, 503);
      assert.equal(readFileSync(file + suffix, "utf8"), "incomplete");
      rmSync(file + suffix);
      pristine();
    }
    const resumed = new DatabaseSync(file);
    t.after(() => resumed.close());
    resumed.exec("UPDATE automations SET name='Resumed' WHERE id='secret-a'");
    const live = await get("/data", headers);
    assert.equal(live.status, 200);
    assert.ok(
      JSON.parse(live.body).tasks.some((task) => task.name === "Resumed"),
    );
    assert.deepEqual(compare(env), { tasks: 3, runs: 2, mismatches: 0 });
  },
);

test(
  "committed WAL and tied sort keys preserve ordered parity",
  { timeout },
  async (t) => {
    const { file, env } = fixture(t);
    const db = new DatabaseSync(file);
    t.after(() => db.close());
    db.exec("PRAGMA journal_mode=WAL; PRAGMA wal_autocheckpoint=0");
    const get = await serve(t, env);
    db.exec("SELECT count(*) FROM automations");
    const before = JSON.parse((await get("/data")).body);
    db.exec(`BEGIN IMMEDIATE;
    UPDATE automations SET name='Same', next_run_at=1730626200000 WHERE id IN ('secret-a','secret-b');
    INSERT INTO automation_runs VALUES ('secret-a','secret-0',1,'ARCHIVED','First',NULL)`);
    assert.deepEqual(JSON.parse((await get("/data")).body).tasks, before.tasks);
    assert.deepEqual(compare(env), { tasks: 3, runs: 2, mismatches: 0 });
    db.exec("COMMIT");
    const after = JSON.parse((await get("/data")).body);
    const tied = after.tasks.filter((task) => task.name === "Same");
    assert.deepEqual(
      tied.map((task) => task.key),
      before.tasks.slice(0, 2).map((task) => task.key),
    );
    assert.equal(tied[0].runs[0].title, "First");
    assert.equal(tied[0].nextRun, "2024-11-03 01:30");
    assert.deepEqual(compare(env), { tasks: 3, runs: 3, mismatches: 0 });
  },
);

test(
  "locked and incompatible databases recover without a restart",
  { timeout },
  async (t) => {
    const { home, file, env } = fixture(t);
    const policy = syntheticPolicy(home);
    const get = await serve(
      t,
      { ...env, BONSAI_ACCESS: policy.file },
      "origin",
    );
    const headers = policy.identity();
    const db = new DatabaseSync(file);
    t.after(() => db.close());
    async function unavailable() {
      const res = await get("/data", headers);
      assert.equal(res.status, 503);
      assert.doesNotMatch(res.body, /secret|sqlite|locked|automations|tasks/i);
      assert.throws(() => readLocal({ home }));
    }
    async function fresh(name) {
      db.prepare("UPDATE automations SET name=? WHERE id='secret-a'").run(name);
      const res = await get("/data", headers);
      assert.equal(res.status, 200);
      assert.ok(JSON.parse(res.body).tasks.some((task) => task.name === name));
      assert.equal(compare(env).mismatches, 0);
    }
    assert.equal((await get("/data", headers)).status, 200);
    db.exec("BEGIN EXCLUSIVE");
    try {
      await unavailable();
    } finally {
      db.exec("ROLLBACK");
    }
    await fresh("Unlocked");
    db.exec("ALTER TABLE automation_runs RENAME COLUMN status TO unavailable");
    await unavailable();
    db.exec("ALTER TABLE automation_runs RENAME COLUMN unavailable TO status");
    await fresh("Restored");
  },
);

test("invalid origin configuration fails before binding", { timeout }, (t) => {
  const { home, env } = fixture(t);
  const { file } = syntheticPolicy(home);
  const policy = JSON.parse(readFileSync(file));
  for (const bad of [
    { publicKeys: {} },
    { keySource: "cloudflare" },
    { keySource: "unknown" },
    { publicKeys: { ...policy.publicKeys, other: "YQ==" } },
    { owner: "" },
    { audience: " " },
    { issuer: "http://example.invalid" },
    { host: "bad host" },
  ]) {
    writeFileSync(file, JSON.stringify({ ...policy, ...bad }));
    const result = spawnSync(binary, ["origin"], {
      env: { ...env, BONSAI_ACCESS: file },
      timeout: 3000,
      encoding: "utf8",
    });
    assert.equal(result.stdout, "");
    assert.equal(result.status, 1);
    assert.doesNotMatch(
      result.stderr,
      /owner|example|policy|secret|bonsai-test/i,
    );
  }
});

test(
  "restart on the same port, rotate pins and restore fixture policy",
  { timeout },
  async (t) => {
    const { home, env } = fixture(t);
    const first = syntheticPolicy(home, "first");
    const original = readFileSync(first.file);
    const settings = { ...env, BONSAI_ACCESS: first.file };
    let get = await serve(t, settings, "origin");
    const port = get.port;
    const second = syntheticPolicy(home, "second");
    async function check(active, retired) {
      for (const path of ["/", "/data", "/app.js", "/styles.css"]) {
        assert.equal((await get(path, active.identity())).status, 200);
        assert.equal((await get(path, retired.identity())).status, 403);
        assert.equal((await get(path, { host: active.host })).status, 403);
      }
    }
    async function restart() {
      const stopped = once(get.child, "exit");
      get.child.kill();
      await stopped;
      get = await serve(
        t,
        { ...settings, BONSAI_PORT: String(port) },
        "origin",
      );
      assert.equal(get.port, port);
    }
    // A replacement on disk takes effect only after the origin restarts.
    const replacement = readFileSync(first.file);
    await check(first, second);
    const overlap = JSON.parse(original);
    Object.assign(overlap.publicKeys, JSON.parse(replacement).publicKeys);
    writeFileSync(first.file, JSON.stringify(overlap));
    await restart();
    const unknown = syntheticPolicy(home, "unknown");
    await check(first, unknown);
    await check(second, unknown);
    writeFileSync(first.file, replacement);
    await restart();
    await check(second, first);
    writeFileSync(first.file, original);
    await restart();
    await check(first, second);
  },
);
