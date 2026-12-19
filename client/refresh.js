import { data, snapshot, body, head, pick } from "./dom.js";
import { ui, s, projects, rebuild, resetPositions, seed } from "./state.js";
import { today, updateDay } from "./calendar.js";
import { render } from "./render.js";
import { ico, icons } from "./markup.js";

function remap(routes, byKey) {
  const mapped = [];
  for (const route of routes) {
    const old = data[route.id];
    const task = byKey.get(old.key);
    if (!task) break;
    const id = task.index;
    let run = route.run;
    if (run >= 0) {
      const key = old.runs[run]?.key;
      run = task.runs.findIndex((item) => item.key === key);
      if (run < 0) break;
    }
    const val =
      route.action === "subpage"
        ? route.val
        : run >= 0
          ? id + "," + run
          : String(id);
    mapped.push({ ...route, id, run, val });
  }
  return mapped;
}

function apply(next) {
  const byKey = new Map(next.tasks.map((t) => [t.key, t]));
  const scroll = body.scrollTop;
  ui.details[s.tab] = ui.timeline;
  ui.details = ui.details.map((routes) => remap(routes, byKey));
  ui.timeline = ui.details[s.tab];
  const top = ui.timeline.at(-1);
  s.detail = top?.id ?? -1;
  s.run = top?.run ?? -1;
  if (s.day === today) s.day = next.today;
  updateDay(next.today);
  data.splice(0, data.length, ...next.tasks);
  Object.assign(snapshot, next, { tasks: data });
  rebuild();
  if (s.p && !projects.includes(s.p)) {
    Object.assign(s, seed());
    resetPositions();
    ui.mainSearch = "";
    render();
  } else render(scroll);
}

function controls() {
  const slot = pick(".meta span:last-child");
  slot.innerHTML =
    '<button type="button" class="refresh" aria-label="Refresh automations"><span></span>' +
    ico("refresh-cw") +
    "</button>";
  const button = slot.querySelector("button");
  const text = button.querySelector("span");
  const banner = document.createElement("button");
  banner.type = "button";
  banner.className = "refreshError";
  banner.hidden = true;
  banner.setAttribute("aria-live", "polite");
  head.after(banner);
  icons();
  function show(state) {
    button.disabled = state === "busy";
    text.textContent = button.disabled
      ? "Updating…"
      : "Updated " + snapshot.label.slice(16, 21);
    banner.hidden = !["failed", "login"].includes(state);
    banner.textContent =
      state === "login"
        ? "Sign in again to refresh · Reload"
        : "Showing older data · Tap to retry";
  }
  show("ready");
  return { button, banner, show };
}

async function request() {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 10000);
  try {
    const response = await fetch("/data", {
      cache: "no-store",
      redirect: "manual",
      signal: controller.signal,
    });
    if (
      response.type === "opaqueredirect" ||
      [401, 403].includes(response.status)
    )
      return null;
    if (!response.ok) throw Error("Refresh failed");
    const next = await response.json();
    if (!next.live || !Array.isArray(next.tasks))
      throw Error("Invalid response");
    return next;
  } finally {
    clearTimeout(timer);
  }
}

export function startRefresh() {
  if (!snapshot.live) return;
  const { button, banner, show } = controls();
  let busy = false,
    login = false,
    waiting = false;
  const blocked = () =>
    document.hidden || ui.dialog || document.activeElement?.tagName === "INPUT";
  async function refresh() {
    if (busy) return;
    if (blocked()) {
      waiting = true;
      return;
    }
    busy = true;
    waiting = false;
    show("busy");
    try {
      const next = await request();
      login = !next;
      if (login) {
        show("login");
        return;
      }
      if (blocked()) {
        waiting = true;
        show("ready");
        return;
      }
      if (
        next.today !== today ||
        JSON.stringify(next.tasks) !== JSON.stringify(data)
      )
        apply(next);
      snapshot.label = next.label;
      show("ready");
    } catch {
      login = false;
      show("failed");
    } finally {
      busy = false;
    }
  }
  listen(
    button,
    banner,
    refresh,
    () => login,
    () => waiting && !blocked(),
  );
}
function listen(button, banner, refresh, needsLogin, pending) {
  button.onclick = refresh;
  banner.onclick = () => (needsLogin() ? location.reload() : refresh());
  document.addEventListener("visibilitychange", () => {
    if (!document.hidden) refresh();
  });
  window.addEventListener("pageshow", (event) => {
    if (event.persisted) refresh();
  });
  window.addEventListener("online", refresh);
  document.addEventListener("focusout", () =>
    setTimeout(() => {
      if (pending()) refresh();
    }, 250),
  );
  setInterval(() => {
    if (!document.hidden) refresh();
  }, 60000);
}
