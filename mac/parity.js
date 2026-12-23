import { JSDOM } from "jsdom";
import { runInContext } from "node:vm";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { binary, fixture, syntheticPolicy, serve } from "./fixtures.js";
import "./diagnostics.js";
import "./recovery.js";
import "./large-folders.test.js";
import "./observe.test.js";
import { DatabaseSync } from "node:sqlite";
import test from "node:test";
import { compare } from "./compare.js";
import { readLocal } from "../reader/local.js";

test("full reader parity, optional thread metadata, DST and no writes", (t) => {
  const { home, file, env } = fixture(t);
  const before = readFileSync(file);
  const expected = { tasks: 3, runs: 2, mismatches: 0 };
  assert.deepEqual(compare(env), expected);
  const state = new DatabaseSync(join(home, "state_5.sqlite"));
  state.exec(
    "CREATE TABLE threads(id,cwd,conversation); INSERT INTO threads VALUES ('secret-chat','/secret/Project','secret')",
  );
  assert.deepEqual(compare(env), expected);
  state.exec("DROP TABLE threads");
  state.close();
  assert.deepEqual(compare({ ...env, BONSAI_ZONE: "UTC" }), expected);
  assert.deepEqual(readFileSync(file), before);
});

test(
  "real loopback HTTP, fresh reads, web assets, privacy and errors",
  { timeout: 20000 },
  async (t) => {
    const { home, file, env } = fixture(t);
    const get = await serve(t, env);
    const page = await get("/");
    assert.equal(page.status, 200);
    assert.doesNotMatch(page.body, /secret|prompt|summary|orphan|<\/script>"/);
    const payload = JSON.parse(
      page.body.match(/<script id="cx-data"[^>]*>([\s\S]*?)<\/script>/)[1],
    );
    const node = readLocal({
      home,
      zone: env.BONSAI_ZONE,
      labels: JSON.parse(readFileSync(env.BONSAI_LABELS)),
    });
    assert.deepEqual(payload.tasks, node.tasks);
    for (const path of ["/", "/data?fresh", "/styles.css", "/app.js"]) {
      const res = await get(path);
      assert.equal(res.status, 200);
      assert.match(
        res.headers["content-security-policy"],
        /frame-ancestors 'none'/,
      );
      assert.equal(res.headers["cache-control"], "private, no-store");
      assert.equal(res.headers["referrer-policy"], "no-referrer");
      assert.equal(res.headers["x-content-type-options"], "nosniff");
      assert.equal(res.headers["cross-origin-resource-policy"], "same-origin");
      if (path.endsWith("js") || path.endsWith("css"))
        assert.equal(res.body, readFileSync("dist" + path, "utf8"));
      assert.equal((await get(path, {}, "HEAD")).body, "");
      assert.equal((await get(path, { host: "example.invalid" })).status, 403);
      assert.equal(
        (await get(path, { "Sec-Fetch-Site": "cross-site" })).status,
        403,
      );
      assert.equal(
        (await get(path, { "X-Forwarded-For": "127.0.0.1" })).status,
        403,
      );
      assert.equal((await get(path, {}, "POST")).status, 404);
    }
    assert.equal((await get("/package.json")).status, 404);
    const db = new DatabaseSync(file);
    db.exec("UPDATE automations SET name='Updated' WHERE id='secret-c'");
    assert.equal(
      JSON.parse((await get("/data")).body).tasks[2].name,
      "Updated",
    );
    db.exec("UPDATE automations SET status='INVALID'");
    db.close();
    const failure = await get("/data");
    assert.equal(failure.status, 503);
    assert.doesNotMatch(failure.body, /secret|INVALID|sqlite|bonsai-test/);
  },
);

test(
  "authenticated mode never falls back and gates every resource",
  { timeout: 20000 },
  async (t) => {
    const { home, env } = fixture(t);
    assert.equal(
      spawnSync(binary, ["origin"], { env, timeout: 3000 }).status,
      1,
    );
    const { host, identity, file } = syntheticPolicy(home);
    const settings = { ...env, BONSAI_ACCESS: file };
    assert.equal(
      spawnSync(binary, ["serve"], { env: settings, timeout: 3000 }).status,
      1,
    );
    const get = await serve(t, settings, "origin");
    for (const path of ["/", "/data", "/styles.css", "/app.js"]) {
      const denied = [
        { host },
        identity({ email: "other" }),
        identity({ exp: 0 }),
        identity({}, { kid: "unknown" }),
        identity({ iat: 4102444800 }),
      ];
      for (const method of ["GET", "HEAD"]) {
        for (const headers of denied) {
          const response = await get(path, headers, method);
          assert.equal(response.status, 403);
          assert.equal(response.body, method === "HEAD" ? "" : "Forbidden");
        }
        assert.equal((await get(path, identity(), method)).status, 200);
      }
    }
    for (const headers of [
      { ...identity(), host: "wrong.invalid" },
      identity({ aud: ["other"] }),
      identity({ iss: "other" }),
      identity({ nbf: 4102444800 }),
      identity({}, { alg: "none" }),
      {
        host,
        "Cf-Access-Jwt-Assertion": identity()["Cf-Access-Jwt-Assertion"] + "a",
      },
    ])
      assert.equal((await get("/data", headers)).status, 403);
  },
);

test(
  "Swift page renders the existing client and refreshes in place",
  { timeout: 20000 },
  async (t) => {
    const { file, env } = fixture(t);
    const get = await serve(t, env);
    const dom = new JSDOM((await get("/")).body, {
      runScripts: "outside-only",
      pretendToBeVisual: true,
      url: "http://127.0.0.1/",
    });
    t.after(() => dom.window.close());
    const { window } = dom;
    window.matchMedia = () => ({ matches: true });
    window.fetch = async (path) => {
      const { status, body } = await get(path);
      return new Response(body, { status });
    };
    runInContext((await get("/app.js")).body, dom.getInternalVMContext());
    const doc = window.document;
    assert.equal(doc.querySelector("h2").textContent, "Projects");
    doc.querySelector('[data-do="project"][data-val="Orchard"]').click();
    doc.querySelector('[data-do="library"]').click();
    const refresh = doc.querySelector(".refresh");
    const task = doc.querySelector('[data-do="task"]');
    assert.ok(task);
    await refresh.onclick();
    assert.ok(
      task.isConnected,
      "unchanged data should preserve the rendered row",
    );
    const db = new DatabaseSync(file);
    db.exec("UPDATE automations SET name='Renamed' WHERE id='secret-a'");
    db.close();
    await refresh.onclick();
    assert.match(doc.querySelector(".scroll").textContent, /Renamed/);
    assert.doesNotMatch(
      doc.querySelector(".scroll").textContent,
      /Sentry issues/,
    );
  },
);

test("only the authenticated owner can read reports and individual prompts", async (t) => {
  const { home, env } = fixture(t);
  const policy = syntheticPolicy(home);
  const auth = policy.identity();
  const preview = await serve(t, env);
  const origin = await serve(
    t,
    { ...env, BONSAI_ACCESS: policy.file },
    "origin",
  );
  const inventory = await origin("/data", auth);
  const { tasks } = JSON.parse(inventory.body);
  assert.doesNotMatch(inventory.body, /prompt|summary/i);
  const task = tasks.find((item) => item.name === "A");
  const path = "/prompt/" + task.key;
  for (const resource of ["/audit", path]) {
    assert.equal((await preview(resource)).status, 404);
    assert.equal((await origin(resource)).status, 403);
    assert.equal(
      (await origin(resource, policy.identity({ email: "other" }))).status,
      403,
    );
    assert.equal((await origin(resource, auth, "POST")).status, 404);
    assert.equal(
      (await origin(resource, auth)).headers["cache-control"],
      "private, no-store",
    );
  }
  assert.deepEqual(JSON.parse((await origin(path, auth)).body), {
    prompt: "prompt",
  });
  assert.equal((await origin("/prompt/secret-a", auth)).status, 404);
  const reports = JSON.parse((await origin("/audit", auth)).body);
  assert.deepEqual(
    reports,
    task.runs.map(({ key }) => ({
      taskKey: task.key,
      runKey: key,
      inboxSummary: "summary",
    })),
  );
});
