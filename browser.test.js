import { JSDOM } from "jsdom";
import { runInContext } from "node:vm";
import { createServer } from "node:http";
import { once } from "node:events";
import test from "node:test";
import assert from "node:assert/strict";
import { preview } from "./server.js";
import { sample } from "./sample.js";

async function browser(t, fixture = sample) {
  const server = createServer(preview(fixture)).listen(0, "127.0.0.1");
  t.after(() => server.close());
  await once(server, "listening");
  const url = "http://127.0.0.1:" + server.address().port;
  const dom = new JSDOM(await (await fetch(url)).text(), {
    runScripts: "outside-only",
    url,
  });
  t.after(() => dom.window.close());
  dom.window.matchMedia = () => ({ matches: true });
  const errors = [];
  dom.window.addEventListener("error", (event) => errors.push(event.message));
  runInContext(
    await (await fetch(url + "/app.js")).text(),
    dom.getInternalVMContext(),
  );
  const doc = dom.window.document;
  const click = (action, value) => {
    const selector =
      '[data-do="' +
      action +
      '"]' +
      (value === undefined ? "" : '[data-val="' + value + '"]');
    const button = doc.querySelector(selector);
    assert.ok(button, selector);
    button.click();
    assert.deepEqual(errors, []);
  };
  return { doc, click, view: () => doc.querySelector(".scroll").textContent };
}

test("starts in Projects and keeps applied filters when switching tabs", async (t) => {
  const { doc, click, view } = await browser(t);
  assert.equal(doc.querySelector("h2").textContent, "Projects");
  click("project", "Orchard");
  click("filters");
  click("f", "Dependabot");
  click("apply");
  assert.match(view(), /Review dependency updates/);
  assert.doesNotMatch(view(), /Triage new issues/);
  click("tab", 1);
  click("status", "Paused");
  assert.match(view(), /Review dependency updates/);
  click("task", 1);
  assert.match(view(), /Previous schedule/);
  click("subpage", -4);
  assert.match(view(), /Orchard/);
  click("back");
  click("back");
  assert.match(view(), /Review dependency updates/);
});

test("cancel discards the draft and history drills into a previous result", async (t) => {
  const { click, view, doc } = await browser(t);
  click("project", "Orchard");
  click("filters");
  click("f", "Dependabot");
  click("close");
  assert.ok(doc.querySelector(".shade").hidden);
  click("task", 0);
  assert.doesNotMatch(view(), /Issue queue clear/);
  click("subpage", -2);
  click("result", "0,1");
  assert.match(view(), /No new reports/);
  click("tab", 2);
  assert.match(view(), /Triage new issues/);
  click("week", 7);
  assert.match(view(), /No entries/);
  click("tab", 3);
  assert.match(view(), /Issue queue clear/);
});

test("folder names and run content stay plain text", async (t) => {
  const fixture = structuredClone(sample);
  fixture.tasks[0].project = "<img src=x>";
  fixture.tasks[0].runs[0].summary = "</script><img src=x>";
  const { click, doc, view } = await browser(t, fixture);
  assert.match(view(), /<img src=x>/);
  assert.equal(doc.querySelector("img"), null);
  click("tab", 3);
  assert.match(view(), /<\/script><img src=x>/);
  assert.equal(doc.querySelector("img"), null);
});

test("a successful empty read has a distinct empty state", async (t) => {
  const { view } = await browser(t, { ...sample, tasks: [] });
  assert.match(view(), /No automations found/);
});
