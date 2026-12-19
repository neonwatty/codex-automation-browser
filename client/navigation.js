import { s, resetPositions, seed, ui, positions } from "./state.js";
import { data, body, pick, app, head, nav } from "./dom.js";
import { tabs } from "./markup.js";
import { render } from "./render.js";
import { move } from "./motion.js";
import { today, add } from "./calendar.js";
function clearFilters() {
  s.f = [];
  s.freq = [];
  s.q = "";
  resetPositions();
}
let announceTimer;
function announce() {
  clearTimeout(announceTimer);
  const dir = !s.tab && !s.p,
    heading =
      (data[s.detail] && body.querySelector("h2")?.textContent) ||
      (s.tab === 4
        ? ui.type || "Types"
        : dir
          ? "Projects"
          : (s.p || "All projects") + ", " + tabs[s.tab]);
  const message = dir
    ? body.querySelectorAll("[data-do=project]").length + " projects"
    : body.querySelector(".hero small,.section span,.empty b")?.innerText || "";
  announceTimer = setTimeout(() => {
    pick(".spoken").textContent = heading + (message ? ", " + message : "");
  }, 170);
}
function focusOn(action, val, container = app) {
  const candidates = [...container.querySelectorAll("button[data-do]")];
  const target =
    candidates.find(
      (b) =>
        b.dataset.do === action &&
        (val === undefined || b.dataset.val === String(val)),
    ) || head.querySelector("button,input");
  target?.focus({ preventScroll: true });
}
function showDirectory() {
  const old = s.p;
  Object.assign(s, seed());
  resetPositions();
  render(ui.returnPos);
  move(body, "translateX(-22px)");
  if (
    old &&
    [...body.querySelectorAll("[data-do=project]")].some(
      (b) => b.dataset.val === old,
    )
  )
    focusOn("project", old);
  else head.querySelector("input")?.focus({ preventScroll: true });
  announce();
}
function changeTab(i) {
  if (s.tab === 0 && !s.p) ui.returnPos = body.scrollTop;
  ui.details[s.tab] = ui.timeline;
  if (!ui.timeline.length) positions[s.tab] = body.scrollTop;
  else ui.timeline.at(-1).scroll = body.scrollTop;
  const same = i === s.tab;
  const direction = [0, 4, 1, 2, 3];
  const delta = direction.indexOf(i) - direction.indexOf(s.tab);
  if (same && i === 4 && ui.type) {
    ui.type = "";
    ui.typeFreq = [];
  }
  if (same && i === 0 && s.p) {
    showDirectory();
    return;
  }
  if (same) ui.details[i] = [];
  ui.timeline = ui.details[i];
  const route = ui.timeline.at(-1);
  s.detail = route?.id ?? -1;
  s.run = route?.run ?? -1;
  s.tab = i;
  if (same) positions[i] = 0;
  render(route?.scroll ?? positions[i]);
  focusOn("tab", i, nav);
  move(body, delta ? "translateX(" + Math.sign(delta) * 16 + "px)" : "none");
  announce();
}
function updateScope(k, v) {
  if (
    k === "project" ||
    k === "selectProject" ||
    k === "allTasks" ||
    k === "allresults"
  ) {
    if (s.tab === 0 && !s.p) ui.returnPos = body.scrollTop;
    s.p = v;
    if (k === "selectProject") {
      resetPositions();
      ui.mainSearch = "";
      ui.returnPos = 0;
    } else {
      clearFilters();
      s.st = "Active";
      s.day = today;
    }
    if (k === "allTasks") {
      s.tab = 1;
      s.st = "All";
    }
    if (k === "allresults") s.tab = 3;
  }
  if (k === "reset") clearFilters();
  if (k === "noquery") {
    s.q = "";
    resetPositions();
  }
  if (k === "remove") {
    s.f = s.f.filter((t) => t !== v);
    s.freq = s.freq.filter((t) => t !== v);
    resetPositions();
  }
  if (k === "status" || k === "library") {
    if (k === "library") positions[s.tab] = body.scrollTop;
    s.st = v;
    s.tab = 1;
    ui.timeline = ui.details[1] = [];
  }
  if (k === "day") s.day = v;
  if (k === "week") s.day = add(s.day, +v);
}
function typeAction(k, v) {
  if (k === "type") {
    ui.typePos = body.scrollTop;
    ui.type = v;
    ui.typeFreq = [];
  } else if (k === "typeBack") {
    ui.type = "";
    ui.typeFreq = [];
  } else if (k === "removeType")
    ui.typeFreq = ui.typeFreq.filter((f) => f !== v);
  else if (k === "resetType") ui.typeFreq = [];
  else return false;
  render(k === "typeBack" ? ui.typePos : 0);
  if (k === "typeBack") focusOn("type", v, body);
  else focusOn("typeBack");
  move(body, k === "typeBack" ? "translateX(-22px)" : "translateX(22px)");
  announce();
  return true;
}
function navigate(k, v) {
  if (typeAction(k, v)) return;
  if (k === "tab") {
    changeTab(+v);
    return;
  }
  if (k === "directory") {
    showDirectory();
    return;
  }
  updateScope(k, v);
  if (k === "task" || k === "result" || k === "subpage") {
    if (!ui.timeline.length) positions[s.tab] = body.scrollTop;
    else ui.timeline.at(-1).scroll = body.scrollTop;
    const [id, idx] =
      k === "subpage" ? [s.detail, Number(v)] : v.split(",").map(Number);
    s.detail = id;
    s.run = idx ?? -1;
    if (ui.timeline.at(-1)?.id !== id || ui.timeline.at(-1)?.run !== s.run)
      ui.timeline.push({ id, run: s.run, action: k, val: v, scroll: 0 });
  }
  let prev;
  if (k === "back") {
    prev = ui.timeline.pop();
    s.detail = ui.timeline.at(-1)?.id ?? -1;
    s.run = ui.timeline.at(-1)?.run ?? -1;
  }
  render(k === "back" ? (ui.timeline.at(-1)?.scroll ?? positions[s.tab]) : 0);
  if (k === "back") {
    if (prev) focusOn(prev.action, prev.val, body);
    move(body, "translateX(-22px)");
  } else if (k === "task" || k === "result" || k === "subpage") {
    focusOn("back");
    move(body, "translateX(22px)");
  } else if (k === "project") {
    focusOn("directory");
    move(body, "translateX(22px)");
  } else if (k === "week") {
    focusOn(k, v);
    move(pick(".week"), "translateX(" + (+v > 0 ? 32 : -32) + "px)");
  } else if (k === "day") {
    focusOn(k, v);
    move(body.querySelector(".box,.empty"));
  } else if (k === "status" || k === "library") focusOn("status", v);
  else if (k === "selectProject" || k === "allTasks" || k === "allresults")
    focusOn("choose");
  else {
    focusOn("filters");
    if (k === "apply" || k === "remove") move(body, "translateY(7px)");
  }
  announce();
}
export { announce, navigate };
