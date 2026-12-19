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
    pretendToBeVisual: true,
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

function liveFixture() {
  const fixture = structuredClone(sample);
  fixture.live = true;
  fixture.label = "Read 2026-12-19 07:06 · America/Phoenix";
  for (const task of fixture.tasks) {
    task.key = "task-" + task.index;
    task.runs.forEach((r, j) => (r.key = "run-" + j));
  }
  return fixture;
}

test("refresh keeps the selected project and result when tasks and runs shift", async (t) => {
  const fixture = liveFixture();
  const { doc, click, view } = await browser(t, fixture);
  click("project", "Orchard");
  click("task", 0);
  click("subpage", -2);
  click("result", "0,1");
  const run = fixture.tasks[0].runs[1];
  run.title = "Updated result";
  fixture.tasks[0].runs.unshift({
    ...run,
    key: "different",
    title: "Newest result",
  });
  fixture.tasks.reverse().forEach((task, i) => (task.index = i));
  doc.defaultView.fetch = async () => ({ ok: true, json: async () => fixture });
  await doc.querySelector(".refresh").onclick();
  assert.match(view(), /Updated result/);
  click("back");
  assert.match(view(), /Newest result/);
  click("back");
  assert.match(view(), /Triage new issues/);
  click("back");
  assert.match(view(), /Orchard/);
});

test("a failed refresh keeps the previous page and retry respects filters", async (t) => {
  const fixture = liveFixture();
  const { doc, click, view } = await browser(t, fixture);
  click("project", "Orchard");
  click("filters");
  click("f", "Dependabot");
  click("apply");
  const previous = view();
  const button = doc.querySelector(".refresh");
  const warning = doc.querySelector(".refreshError");
  doc.defaultView.fetch = async () => ({ status: 503, ok: false });
  await button.onclick();
  assert.equal(view(), previous);
  assert.ok(!warning.hidden);
  fixture.tasks[1].name = "Updated dependency review";
  doc.defaultView.fetch = async () => ({ ok: true, json: async () => fixture });
  await warning.onclick();
  assert.ok(warning.hidden);
  assert.match(view(), /Updated dependency review/);
  assert.doesNotMatch(view(), /Triage new issues/);
  doc.defaultView.fetch = async () => ({ type: "opaqueredirect" });
  await button.onclick();
  assert.match(warning.textContent, /Sign in again/);
});

test("foreground refresh updates the directory and a removed project returns to Projects", async (t) => {
  const fixture = liveFixture();
  const { doc, click, view } = await browser(t, fixture);
  click("project", "Orchard");
  fixture.tasks = fixture.tasks.filter((task) => task.project !== "Orchard");
  fixture.tasks.forEach((task, i) => (task.index = i));
  doc.defaultView.fetch = async () => ({ ok: true, json: async () => fixture });
  doc.dispatchEvent(new doc.defaultView.Event("visibilitychange"));
  await new Promise((resolve) => setImmediate(resolve));
  assert.equal(doc.querySelector("h2").textContent, "Projects");
  assert.doesNotMatch(view(), /Orchard/);
});

test("Types spans projects, groups matches, and preserves independent navigation", async (t) => {
  const sampleCopy = structuredClone(sample);
  const second = sampleCopy.tasks.find((task) => task.project !== "Orchard");
  second.workflows = ["Dependabot", "Issues"];
  second.frequency = "Daily";
  const { doc, view, click } = await browser(t, sampleCopy);
  assert.deepEqual(
    [...doc.querySelectorAll("nav button")].map((b) => b.textContent),
    ["Projects", "Types", "Tasks", "Agenda", "Results"],
  );
  click("project", "Orchard");
  click("tab", 4);
  click("type", "Dependabot");
  assert.ok(view().includes(second.project));
  assert.match(view(), /Orchard/);
  click("filters");
  click("freq", "Interval");
  click("apply");
  assert.ok(!view().includes(second.name));
  click("task", 1);
  click("tab", 0);
  assert.match(view(), /Orchard/);
  click("tab", 4);
  click("back");
  assert.ok(!view().includes(second.name));
  click("typeBack");
  assert.match(view(), /Workflow types/);
});

test("swipe back returns to Types and pulling down refreshes only at the top", async (t) => {
  const fixture = liveFixture();
  const { doc, click } = await browser(t, fixture);
  const win = doc.defaultView;
  let calls = 0;
  win.fetch = async () => {
    calls++;
    return { ok: true, json: async () => fixture };
  };
  const body = doc.querySelector(".scroll");
  const gesture = (x, y) => {
    for (const [action, clientX, clientY] of [
      ["touchstart", 50, 70],
      ["touchmove", x, y],
      ["touchend", x, y],
    ]) {
      const event = new win.Event(action, { bubbles: true, cancelable: true });
      Object.defineProperty(event, "touches", {
        value: [{ clientX, clientY }],
      });
      body.dispatchEvent(event);
    }
  };
  click("tab", 4);
  click("type", "Dependabot");
  gesture(190, 75);
  assert.ok(doc.querySelector("[data-do=type]"));
  body.scrollTop = 100;
  gesture(50, 190);
  assert.equal(calls, 0);
  body.scrollTop = 0;
  gesture(50, 190);
  assert.equal(calls, 1);
});
