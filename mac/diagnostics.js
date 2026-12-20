import assert from "node:assert/strict";
import { once } from "node:events";
import { createInterface } from "node:readline";
import { DatabaseSync } from "node:sqlite";
import test from "node:test";
import { fixture, serve, syntheticPolicy } from "./fixtures.js";

async function origin(t, enabled = true) {
  const { home, env, file } = fixture(t);
  const policy = syntheticPolicy(home);
  const settings = { ...env, BONSAI_ACCESS: policy.file };
  if (enabled) settings.BONSAI_DIAGNOSTICS = "1";
  const get = await serve(t, settings, "origin");
  const lines = createInterface({ input: get.child.stdout });
  async function snapshot() {
    const next = once(lines, "line");
    get.child.stdin.write("diagnostics\n");
    const [line] = await next;
    return JSON.parse(line);
  }
  return { get, snapshot, file, headers: policy.identity(), lines, settings };
}

const hint = (client, trigger, build) => ({
  "X-Bonsai-Client": client,
  "X-Bonsai-Trigger": trigger,
  "X-Bonsai-Build": build,
});

function assertShape(events, start) {
  for (const {
    startedAtMs,
    durationMs,
    client,
    trigger,
    build,
    status,
    ...extra
  } of events) {
    assert.deepEqual(extra, {});
    assert.ok(
      Number.isInteger(startedAtMs) &&
        startedAtMs >= start &&
        startedAtMs <= Date.now(),
    );
    assert.ok(typeof durationMs === "number" && durationMs >= 0);
    assert.ok(client && trigger && status && (!build || build === 2));
  }
}

test(
  "diagnostics record only sanitized reads",
  { timeout: 20000 },
  async (t) => {
    const { get, file, snapshot, headers } = await origin(t);
    const start = Date.now();
    assert.equal((await get("/data", hint("ios", "pull", "2"))).status, 403);
    assert.equal((await get("/app.js", headers)).status, 200);
    assert.equal((await get("/data", headers, "POST")).status, 404);
    assert.equal((await get("/diagnostics", headers)).status, 404);
    assert.deepEqual(await snapshot(), []);
    const expected = [
      ["ios", "pull", 2],
      ["ios", "pull", 2],
      ["ios", "toolbar", 2],
      ["web", "automatic", null],
      ["unknown", "unknown", null],
    ];
    for (const [client, trigger, build] of expected) {
      const hints =
        client === "unknown" ? {} : hint(client, trigger, build ?? "secret");
      const result = await get("/data?token=secret", {
        ...headers,
        ...hints,
        cookie: "secret",
        "User-Agent": "secret",
      });
      assert.equal(result.status, 200);
    }
    const db = new DatabaseSync(file);
    db.exec("UPDATE automations SET status='INVALID'");
    db.close();
    const result = await get(
      "/",
      { ...headers, ...hint("secret", "secret", "secret") },
      "HEAD",
    );
    assert.equal(result.status, 503);
    const events = await snapshot();
    assert.deepEqual(
      events.map(({ client, trigger, build, status }) => [
        client,
        trigger,
        build ?? null,
        status,
      ]),
      [
        ...expected.map((row) => [...row, 200]),
        ["unknown", "unknown", null, 503],
      ],
    );
    assertShape(events, start);
  },
);

test(
  "the console is opt-in and absent from preview",
  { timeout: 15000 },
  async (t) => {
    const { get, headers, lines } = await origin(t, false);
    const { env } = fixture(t);
    const preview = await serve(t, { ...env, BONSAI_DIAGNOSTICS: "1" });
    for (const [fetch, output, identity] of [
      [get, lines, headers],
      [preview, createInterface({ input: preview.child.stdout }), {}],
    ]) {
      const messages = [];
      output.on("line", (line) => messages.push(line));
      fetch.child.stdin.end("diagnostics\n");
      assert.equal((await fetch("/data", identity)).status, 200);
      const closed = once(fetch.child, "close");
      fetch.child.kill();
      await closed;
      assert.deepEqual(messages, []);
    }
  },
);

test(
  "bounded history, disconnected console and empty restart",
  { timeout: 30000 },
  async (t) => {
    const { get, snapshot, headers, settings } = await origin(t);
    const oldest = { ...headers, ...hint("ios", "toolbar", "9999") };
    assert.equal((await get("/data", oldest)).status, 200);
    const unknown = { ...headers, ...hint("ios", "automatic", "0001") };
    for (let i = 0; i < 256; i++)
      assert.equal((await get("/data", unknown)).status, 200);
    const entries = await snapshot();
    assert.equal(entries.length, 256);
    assert.ok(
      entries.every(
        (entry) => entry.trigger === "unknown" && !("build" in entry),
      ),
    );
    get.child.stdout.pause();
    get.child.stdin.write("diagnostics\n".repeat(32));
    assert.equal((await get("/data", headers)).status, 200);
    get.child.stdout.destroy();
    for (let i = 0; i < 3; i++)
      assert.equal((await get("/data", headers)).status, 200);
    const closed = once(get.child, "close");
    get.child.kill();
    await closed;
    const restarted = await serve(t, settings, "origin");
    const output = createInterface({ input: restarted.child.stdout });
    const next = once(output, "line");
    restarted.child.stdin.write("diagnostics\n");
    assert.deepEqual(JSON.parse((await next)[0]), []);
  },
);
