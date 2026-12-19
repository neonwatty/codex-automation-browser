import { s, ui } from "./state.js";
import {
  tabs,
  single,
  story,
  section,
  box,
  fact,
  esc,
  blockWrap,
  btn,
  ico,
  chevron,
  linkRow,
} from "./markup.js";
import { toD, stamp, briefStamp } from "./calendar.js";
import { snapshot, data } from "./dom.js";
function panelName(route) {
  if (!route && s.tab === 4) return ui.type || "Types";
  if (!route) return s.tab === 0 && s.p ? s.p : tabs[s.tab];
  return route.run >= 0
    ? "Result"
    : {
        "-1": "Automation",
        "-2": "Run history",
        "-3": "Instructions",
        "-4": "Advanced details",
      }[route.run];
}
function runHistory(t, name) {
  const groupedRuns = new Map();
  for (const [j, it] of t.runs.entries()) {
    const m = toD(it.time).toLocaleDateString("en-US", {
      month: "long",
      year: "numeric",
      timeZone: "UTC",
    });
    if (!groupedRuns.has(m)) groupedRuns.set(m, []);
    groupedRuns
      .get(m)
      .push(
        single(
          "result",
          it.title || "Recorded run",
          stamp(it.time) +
            (it.status === "Pending review" ? " · Needs review" : ""),
          t.index + "," + j,
        ),
      );
  }
  return (
    story("Run history", name) +
    [...groupedRuns]
      .map(([m, rows]) => section(m) + box(rows.join("")))
      .join("")
  );
}
function advanced(t) {
  const profile =
    fact("Name", t.name) +
    fact("Project", t.project) +
    fact("Group source", t.groupSource) +
    fact("Workflow", t.workflows.join(", ")) +
    fact("Tag source", t.workflowSource) +
    fact("Folder", t.repo !== t.project ? t.repo : "") +
    fact("Mode", t.mode) +
    fact("Model", t.model);
  const times =
    fact("Schedule", t.schedule) +
    fact("Last run", t.lastRun && stamp(t.lastRun)) +
    fact("Next target", t.nominalTarget && stamp(t.nominalTarget)) +
    fact("Planned start", t.nextRun && stamp(t.nextRun));
  return (
    story("Advanced details") +
    box(profile) +
    section("Schedule · " + snapshot.zone) +
    box(times) +
    '<p class="minor">' +
    esc(snapshot.label) +
    "</p>"
  );
}
function detail() {
  const t = data[s.detail],
    r = t.runs[s.run],
    name = t.name,
    prior = ui.timeline.at(-2);
  if (s.run === -2) return runHistory(t, name);
  if (s.run === -4) return advanced(t);
  if (s.run === -3)
    return (
      story("Instruction summary", name) +
      box('<p class="prose">' + esc(t.note) + "</p>") +
      '<p class="minor">This snapshot contains a summary of the instructions.</p>'
    );
  if (r) {
    const fromTask = prior?.id === t.index && prior.run === -1;
    return (
      story(r.title || "Recorded run", briefStamp(r.time), t.project) +
      (r.summary ? box('<p class="prose">' + esc(r.summary) + "</p>") : "") +
      blockWrap(box(fact("Inbox status", r.status))) +
      section("Automation") +
      (fromTask
        ? single("back", name, t.status, "")
        : single("task", name, t.status, t.index))
    );
  }
  return overview(t, name);
}
function overview(t, name) {
  const last = t.runs[0],
    purpose =
      (t.note || "").split(". ")[0] + (t.note?.includes(". ") ? "." : "");
  const location = t.project === s.p && s.tab === 0 ? "" : t.project;
  const about = story(name, t.note ? purpose : "", location);
  const repeat =
    t.frequency === "Daily"
      ? "Every day"
      : t.frequency === "Weekly" || t.frequency === "Weekdays"
        ? t.schedule.split(" · ")[0]
        : t.schedule;
  const next = t.nextRun ? fact("Next run", briefStamp(t.nextRun)) : "";
  const cadence =
    t.frequency === "One-time"
      ? fact("Schedule", "One-time")
      : fact(
          t.status === "Paused" ? "Previous schedule" : "Repeats",
          t.nextRun ? repeat : t.schedule,
        );
  const past =
    !last && t.lastRun ? fact("Last run", briefStamp(t.lastRun)) : "";
  const missing =
    t.status === "No next run"
      ? '<p class="minor">Codex has no upcoming time recorded for this task.</p>'
      : "";
  const latest = last
    ? blockWrap(
        btn(
          "result",
          '<span class="stack"><span class="cap">' +
            ico("inbox") +
            "Latest " +
            (last.title ? "result" : "run") +
            "</span><b>" +
            esc(last.title || "Recorded run") +
            "</b><small>" +
            briefStamp(last.time) +
            "</small></span>" +
            chevron,
          "highlight",
          t.index + ",0",
        ),
      )
    : "";
  const more =
    (t.runs.length
      ? linkRow("subpage", "history", "Run history", -2, t.runs.length)
      : "") +
    (t.note && t.note !== purpose
      ? linkRow("subpage", "file-text", "Instruction summary", -3)
      : "") +
    linkRow("subpage", "sliders-horizontal", "Advanced details", -4);
  return (
    about + box(next + cadence + past) + missing + latest + blockWrap(box(more))
  );
}
export { panelName, detail };
