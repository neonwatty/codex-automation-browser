import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { once } from "node:events";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { DatabaseSync } from "node:sqlite";
import test from "node:test";
import { setTimeout as pause } from "node:timers/promises";
import { exerciseOperations } from "./operations.test.js";
import { fixture, serve, syntheticPolicy } from "./fixtures.js";

function rss(child) {
  const value = Number(
    execFileSync("ps", ["-o", "rss=", "-p", String(child.pid)], {
      encoding: "utf8",
    }),
  );
  assert.ok(Number.isFinite(value) && value > 0);
  return value;
}

async function stop(get, signal) {
  const done = once(get.child, "exit");
  assert.ok(get.child.kill(signal));
  assert.deepEqual(await done, [0, null]);
  await assert.rejects(get("/data"), { code: "ECONNREFUSED" });
}

async function exercise(get, headers, file) {
  const db = new DatabaseSync(file);
  assert.ok(get.child.kill("SIGSTOP"));
  try {
    for (let attempt = 0; attempt < 20; attempt++) {
      const state = execFileSync(
        "ps",
        ["-o", "state=", "-p", String(get.child.pid)],
        { encoding: "utf8" },
      ).trim();
      if (state.startsWith("T")) break;
      assert.ok(attempt < 19, "Origin did not enter stopped state");
      await pause(50);
    }
    db.exec("UPDATE automations SET name='After resume' WHERE id='secret-a'");
  } finally {
    get.child.kill("SIGCONT");
    db.close();
  }
  const inventory = async () => {
    const res = await get("/data", headers);
    assert.equal(res.status, 200);
    return JSON.parse(res.body);
  };
  assert.ok(
    (await inventory()).tasks.some((task) => task.name === "After resume"),
  );
  for (let i = 0; i < 10; i++) await inventory();
  const warm = rss(get.child);
  for (let i = 0; i < 100; i++) await inventory();
  const growth = rss(get.child) - warm;
  assert.ok(
    growth < 64 * 1024,
    "More than 64 MiB RSS growth over 100 fixture reads",
  );
}

// Simulate a supervisor replacing just the crashed fixture child once.
async function recoverAfterCrash(t, get, settings, launcher, policy) {
  const replacement = once(get.child, "exit").then(([code, signal]) => {
    assert.deepEqual([code, signal], [null, "SIGKILL"]);
    return serve(
      t,
      { ...settings, BONSAI_PORT: String(get.port) },
      "origin",
      launcher,
    );
  });
  assert.ok(get.child.kill("SIGKILL"));
  const recovered = await replacement;
  assert.equal(recovered.port, get.port);
  assert.equal((await recovered("/data", { host: policy.host })).status, 403);
  const fresh = await recovered("/data", policy.identity());
  assert.equal(fresh.status, 200);
  assert.match(fresh.body, /After resume/);
  await stop(recovered, "SIGINT");
}

test("standalone Release origin requires explicit settings, resumes and restarts", async (t) => {
  const { home, env, file } = fixture(t);
  const dir = join(home, "Origin package");
  execFileSync("sh", ["mac/package-origin.sh", dir], { stdio: "inherit" });
  await t.test(
    "exercise the packaged executable",
    { timeout: 120000 },
    async (t) => {
      const launcher = join(dir, "start");
      const policy = syntheticPolicy(home);
      const settings = { ...env, BONSAI_ACCESS: policy.file };
      for (const missing of ["CODEX_HOME", "BONSAI_ACCESS"]) {
        const incomplete = { ...settings };
        delete incomplete[missing];
        const result = spawnSync(launcher, [], {
          cwd: home,
          env: incomplete,
          timeout: 3000,
        });
        assert.equal(result.status, 1);
        assert.equal(result.stdout.length, 0);
      }
      const get = await serve(t, settings, "origin", launcher);
      const collision = spawnSync(launcher, [], {
        cwd: home,
        env: { ...settings, BONSAI_PORT: String(get.port) },
        timeout: 5000,
      });
      assert.equal(collision.status, 1);
      assert.equal(collision.stdout.length, 0);
      const headers = policy.identity();
      assert.equal((await get("/data", { host: policy.host })).status, 403);
      assert.equal(
        (await get("/app.js", headers)).body,
        readFileSync("dist/app.js", "utf8"),
      );
      await exercise(get, headers, file);
      await stop(get, "SIGTERM");
      const again = await serve(
        t,
        { ...settings, BONSAI_PORT: String(get.port) },
        "origin",
        launcher,
      );
      assert.equal(again.port, get.port);
      assert.equal((await again("/data", { host: policy.host })).status, 403);
      assert.match((await again("/data", headers)).body, /After resume/);
      await recoverAfterCrash(t, again, settings, launcher, policy);
      await exerciseOperations(t, dir, get.port);
    },
  );
});
