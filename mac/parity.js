import { JSDOM } from "jsdom";
import { runInContext } from "node:vm";
import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { generateKeyPairSync, sign, createHash } from "node:crypto";
import { once } from "node:events";
import {
  mkdirSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from "node:fs";
import { request } from "node:http";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { DatabaseSync } from "node:sqlite";
import test from "node:test";
import { compare } from "./compare.js";
import { readLocal } from "../reader/local.js";

const binary = "mac/.build/debug/Shadow";
function fixture(t) {
  const home = mkdtempSync(join(tmpdir(), "bonsai-test-"));
  t.after(() => rmSync(home, { recursive: true, force: true }));
  mkdirSync(join(home, "sqlite"));
  const file = join(home, "sqlite", "codex.db");
  const db = new DatabaseSync(file);
  db.exec(`
    CREATE TABLE automations(id,name,kind,status,cwds,target_thread_id,rrule,model,next_run_at,next_run_nominal_at,last_run_at,prompt);
    CREATE TABLE automation_runs(automation_id,thread_id,created_at,status,inbox_title,inbox_summary);
    INSERT INTO automations VALUES
    ('secret-a','A','cron','ACTIVE','["/secret/demo"]',NULL,'FREQ=YEARLY;COUNT=1','model',NULL,1,0,'prompt'),
    ('secret-b','CI检查 自动PR 检查SEO','heartbeat','PAUSED',NULL,'secret-chat','FREQ=HOURLY',NULL,0,0,NULL,'prompt'),
    ('secret-c','Sentry issues','cron','ACTIVE','["/secret/a","/secret/b"]',NULL,
    'RRULE:FREQ=WEEKLY;BYDAY=TU,FR;BYHOUR=7,9;BYMINUTE=5;BYSECOND=0',NULL,1710061200000,1710060600000,NULL,NULL);
    INSERT INTO automation_runs VALUES
    ('secret-a','secret-1',0,'ARCHIVED',NULL,'summary'),
    ('secret-a','secret-2',1,'PENDING_REVIEW','</script>','summary'),
    ('orphan','secret-3',2,'OTHER','orphan','summary');
  `);
  db.close();
  const labels = join(home, "labels");
  writeFileSync(
    labels,
    JSON.stringify({
      aliases: { demo: "Orchard" },
      tags: {
        [createHash("sha256").update("secret-a").digest("hex")]: ["Custom"],
      },
      icons: { Orchard: ["sprout", "acc"] },
    }),
  );
  const env = {
    CODEX_HOME: home,
    BONSAI_LABELS: labels,
    BONSAI_ZONE: "America/Los_Angeles",
  };
  return { home, file, env };
}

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

async function serve(t, env, mode = "serve") {
  const child = spawn(binary, [mode], {
    env,
    stdio: ["ignore", "pipe", "ignore"],
  });
  t.after(async () => {
    if (child.exitCode == null && child.signalCode == null) {
      const done = once(child, "exit");
      child.kill();
      await done;
    }
  });
  const [line] = await Promise.race([
    once(child.stdout, "data"),
    once(child, "exit").then(() => {
      throw new Error("Server exited");
    }),
  ]);
  const port = Number(
    String(line).match(/^Listening on 127\.0\.0\.1:(\d+)/)[1],
  );
  return (path, headers = {}, method = "GET") =>
    new Promise((resolve, reject) => {
      const req = request(
        { hostname: "127.0.0.1", port, path, headers, method, agent: false },
        (res) => {
          let body = "";
          res.setEncoding("utf8");
          res.on("data", (chunk) => (body += chunk));
          res.on("end", () =>
            resolve({ body, status: res.statusCode, headers: res.headers }),
          );
        },
      );
      req.on("error", reject);
      req.setTimeout(5000, () => req.destroy(new Error("timeout")));
      req.end();
    });
}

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

function syntheticPolicy(home) {
  const { privateKey, publicKey } = generateKeyPairSync("rsa", {
    modulusLength: 2048,
  });
  const file = join(home, "policy");
  const host = "inventory.example.invalid",
    issuer = "https://example.cloudflareaccess.com";
  const owner = "owner@example.invalid";
  const publicKeys = {
    test: publicKey.export({ format: "der", type: "pkcs1" }).toString("base64"),
  };
  writeFileSync(
    file,
    JSON.stringify({ host, issuer, owner, audience: "app", publicKeys }),
  );
  const encode = (value) =>
    Buffer.from(JSON.stringify(value)).toString("base64url");
  function identity(changes = {}, header = {}) {
    const claims = {
      iss: issuer,
      aud: ["app"],
      email: owner,
      exp: Math.floor(Date.now() / 1000) + 120,
      ...changes,
    };
    const msg =
      encode({ alg: "RS256", kid: "test", ...header }) + "." + encode(claims);
    const signature = sign("sha256", Buffer.from(msg), privateKey).toString(
      "base64url",
    );
    return { host, "Cf-Access-Jwt-Assertion": msg + "." + signature };
  }
  return { host, identity, file };
}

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
      assert.equal((await get(path, { host })).status, 403);
      assert.equal((await get(path, identity())).status, 200);
    }
    for (const headers of [
      { ...identity(), host: "wrong.invalid" },
      identity({ aud: ["other"] }),
      identity({ email: "other" }),
      identity({ iss: "other" }),
      identity({ exp: 0 }),
      identity({ nbf: 4102444800 }),
      identity({}, { alg: "none" }),
      identity({}, { kid: "unknown" }),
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
