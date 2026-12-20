import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { DatabaseSync } from "node:sqlite";
import test, { before } from "node:test";
import { readLocal } from "../reader/local.js";
import { fixture } from "./fixtures.js";
import { observe } from "./observe.js";

before(() => execFileSync("sh", ["mac/release.sh"], { stdio: "inherit" }));

function advance(file) {
  const db = new DatabaseSync(file);
  try {
    db.exec(
      "UPDATE automations SET next_run_at=1710064800000 WHERE id='secret-c'",
    );
  } finally {
    db.close();
  }
}

test("observe ordered Release parity across a changed schedule without exposing task data", async (t) => {
  const { env, file } = fixture(t);
  let calls = 0;
  const result = await observe(env, 5, () => {
    if (++calls === 2) advance(file);
  });
  assert.deepEqual(result, {
    matched: 3,
    discarded: 0,
    unavailable: 0,
    mismatches: 0,
    changed: true,
  });
});

test("unstable reads cannot prove a schedule change", async (t) => {
  const { env, file } = fixture(t);
  let once = true;
  const result = await observe(
    env,
    4,
    () => {},
    (options) => {
      const value = readLocal(options);
      if (once) {
        advance(file);
        once = false;
      }
      return value;
    },
  );
  assert.deepEqual(result, {
    matched: 3,
    discarded: 1,
    unavailable: 0,
    mismatches: 0,
    changed: false,
  });
});

test("stop on divergence or unavailable input and withhold details", async (t) => {
  const { env } = fixture(t);
  const result = await observe(
    env,
    3,
    () => {},
    (options) => {
      const value = readLocal(options);
      value.tasks[0].name = "secret";
      return value;
    },
  );
  assert.deepEqual(result, {
    matched: 0,
    discarded: 0,
    unavailable: 0,
    mismatches: 1,
    changed: false,
  });
  for (const path of ["", "relative", "/nonexistent-bonsai-test"]) {
    const failure = await observe({ ...env, BONSAI_LABELS: path }, 3, () => {});
    assert.deepEqual(failure, {
      matched: 0,
      discarded: 0,
      unavailable: 1,
      mismatches: 0,
      changed: false,
    });
  }
});

test("CLI refuses implicit home and CI, and unchanged data cannot pass", (t) => {
  const { env } = fixture(t);
  for (const settings of [
    { ...env, CODEX_HOME: "" },
    { ...env, CI: "true" },
    env,
  ]) {
    const result = spawnSync(
      process.execPath,
      ["mac/observe.js", "--private", "3", "1"],
      { env: settings, encoding: "utf8", timeout: 15000 },
    );
    assert.equal(result.status, 1);
    assert.doesNotMatch(
      result.stderr + result.stdout,
      /secret|bonsai-test-|prompt|Orchard/,
    );
    if (settings === env)
      assert.deepEqual(JSON.parse(result.stdout), {
        matched: 3,
        discarded: 0,
        unavailable: 0,
        mismatches: 0,
        changed: false,
      });
    else assert.equal(result.stdout, "");
  }
});
