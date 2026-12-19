import test from "node:test";
import assert from "node:assert/strict";
import { createServer } from "node:http";
import { once } from "node:events";
import { preview } from "./server.js";
import { sample } from "./sample.js";

test("demo covers scheduled, paused, and missing next runs", () => {
  assert.deepEqual(
    new Set(sample.tasks.map((x) => x.status)),
    new Set(["Scheduled", "Paused", "No next run"]),
  );
  sample.tasks.forEach((t, i) => assert.equal(t.index, i));
  assert.ok(sample.tasks.some((t) => t.runs.length));
});
test("serves only the three application resources and safely embeds the snapshot", async (t) => {
  const fixture = structuredClone(sample);
  fixture.tasks[0].note = "</script><p>plain text</p>";
  const server = createServer(preview(fixture)).listen(0, "127.0.0.1");
  t.after(() => server.close());
  await once(server, "listening");
  const base = "http://127.0.0.1:" + server.address().port;
  const res = await fetch(base);
  assert.match(res.headers.get("cache-control"), /no-store/);
  const text = await res.text();
  assert.ok(!text.includes(fixture.tasks[0].note));
  assert.deepEqual(
    JSON.parse(text.match(/<script id="cx-data"[^>]*>([\s\S]*?)<\/script>/)[1]),
    fixture,
  );
  for (const url of ["/styles.css", "/app.js"])
    assert.equal((await fetch(base + url)).status, 200);
  for (const url of [
    "/package.json",
    "/server.js",
    "/sample.js",
    "/private.json",
  ])
    assert.equal((await fetch(base + url)).status, 404);
  assert.equal((await fetch(base, { method: "POST" })).status, 404);
});

test("live mode validates the host before reading and never falls back to stale data", async (t) => {
  let reads = 0;
  const source = () => {
    if (++reads > 1) throw new Error("sensitive details");
    return sample;
  };
  const server = createServer().listen(0, "127.0.0.1");
  t.after(() => server.close());
  await once(server, "listening");
  const host = "127.0.0.1:" + server.address().port;
  const base = "http://" + host;
  server.on("request", preview(source, host));
  assert.equal(
    (await fetch(base.replace("127.0.0.1", "localhost"))).status,
    403,
  );
  assert.equal(
    (await fetch(base, { headers: { "Sec-Fetch-Site": "cross-site" } })).status,
    403,
  );
  await fetch(base + "/app.js");
  await fetch(base, { method: "POST" });
  assert.equal(reads, 0);
  assert.equal((await fetch(base)).status, 200);
  const response = await fetch(base);
  assert.equal(response.status, 503);
  assert.doesNotMatch(await response.text(), /sensitive|Orchard/);
  assert.equal(reads, 2);
});

test("the refresh endpoint is dynamic and uncached", async (t) => {
  let reads = 0;
  const server = createServer(
    preview(() => ({ live: true, tasks: [], reads: ++reads })),
  ).listen(0, "127.0.0.1");
  t.after(() => server.close());
  await once(server, "listening");
  const url = "http://127.0.0.1:" + server.address().port + "/data";
  const first = await fetch(url);
  assert.match(first.headers.get("cache-control"), /no-store/);
  assert.equal((await first.json()).reads, 1);
  assert.equal((await (await fetch(url)).json()).reads, 2);
  assert.equal((await fetch(url, { method: "POST" })).status, 404);
  assert.equal(reads, 2);
});
