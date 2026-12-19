import test from "node:test";
import assert from "node:assert/strict";
import { createServer } from "node:http";
import { once } from "node:events";
import { preview } from "./server.js";
import { sample } from "./sample.js";

test("demo covers scheduled, paused, and missing next runs", () => {
  assert.deepEqual(
    new Set(sample.tasks.map((x) => x.s)),
    new Set(["Scheduled", "Paused", "No next run"]),
  );
  sample.tasks.forEach((t, i) => assert.equal(t.i, i));
  assert.ok(sample.tasks.some((t) => t.r.length));
});
test("serves only the four application resources and safely embeds the snapshot", async (t) => {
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
  for (const url of ["/styles.css", "/app.js", "/icons.js"])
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
