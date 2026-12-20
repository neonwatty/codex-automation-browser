import assert from "node:assert/strict";
import { execFileSync, spawn, spawnSync } from "node:child_process";
import { once } from "node:events";
import { join } from "node:path";
import test from "node:test";
import { fixture, loopback, syntheticPolicy } from "./fixtures.js";

const stage = "bonsai-staging.example.invalid";
const cmd = ["mac/stage.js"];

test("staging rejects missing or non-staging policy before either origin binds", (t) => {
  const { home, env } = fixture(t);
  const { file } = syntheticPolicy(home);
  for (const mode of ["swift", "node"]) {
    for (const settings of [
      { ...env, BONSAI_ACCESS: file },
      { ...env, BONSAI_STAGE_ACCESS: file },
    ]) {
      const run = spawnSync(process.execPath, [...cmd, mode], {
        env: settings,
        timeout: 5000,
        encoding: "utf8",
      });
      assert.equal(run.status, 1);
      assert.equal(run.stdout, "");
      assert.doesNotMatch(run.stderr, /owner@|example\.invalid|bonsai-test-/);
    }
  }
});

async function start(t, env, mode) {
  const child = spawn(process.execPath, [...cmd, mode], {
    env,
    stdio: ["ignore", "pipe", "inherit"],
  });
  t.after(() => {
    if (child.exitCode === null && !child.signalCode) child.kill();
  });
  const line = await Promise.race([
    once(child.stdout, "data").then(([data]) => String(data)),
    once(child, "exit").then(() => {
      throw new Error("Staging stopped early");
    }),
  ]);
  const port = Number(line.match(/^Listening on 127\.0\.0\.1:(\d+)/)[1]);
  const get = loopback(port);
  const stop = async () => {
    const done = once(child, "exit");
    child.kill();
    assert.deepEqual(await done, [0, null]);
  };
  return { port, get, stop };
}

async function verifyReads(get, mode, policy) {
  const { identity, host } = policy;
  const allowed = identity();
  const denied = [
    { host },
    identity({ email: "other@example.invalid" }),
    identity({ aud: ["wrong"] }),
    identity({ iss: "https://wrong.invalid" }),
    identity({ exp: 0 }),
    identity({ nbf: 4102444800 }),
    identity({}, { kid: "unknown" }),
    { ...allowed, host: "other.example.invalid" },
  ];
  for (const path of ["/", "/data", "/app.js", "/styles.css"]) {
    for (const headers of denied) {
      const res = await get(path, headers);
      assert.equal(res.status, 403);
      assert.equal(res.body, "Forbidden");
    }
    const res = await get(path, allowed);
    assert.equal(res.status, 200);
    if (path === "/data") {
      const tasks = JSON.parse(res.body).tasks;
      assert.equal(tasks.length, 3);
      assert.equal(tasks[0].project, "Bonsai staging " + mode);
    }
  }
}

test("standalone Swift to authenticated Node and back with fresh synthetic homes", async (t) => {
  const { home } = fixture(t);
  const dir = join(home, "release");
  execFileSync("sh", ["mac/package-origin.sh", dir], { stdio: "inherit" });
  const policy = syntheticPolicy(home, "staging", stage);
  const settings = {
    BONSAI_STAGE_PACKAGE: dir,
    BONSAI_STAGE_ACCESS: policy.file,
    CODEX_HOME: join(home, "missing"),
    BONSAI_LABELS: join(home, "missing"),
    BONSAI_PORT: "1",
  };
  await t.test("rehearse same-port rollback", { timeout: 60000 }, async (t) => {
    for (const mode of ["swift", "node", "swift"]) {
      const { get, stop, port } = await start(t, settings, mode);
      if (settings.BONSAI_STAGE_PORT)
        assert.equal(String(port), settings.BONSAI_STAGE_PORT);
      settings.BONSAI_STAGE_PORT = String(port);
      try {
        await verifyReads(get, mode, policy);
      } finally {
        await stop();
      }
    }
  });
});
