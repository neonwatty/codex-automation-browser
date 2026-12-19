import { data, snapshot } from "./dom.js";
import { today } from "./calendar.js";
const unique = (arr) => [...new Set(arr)];
let projects, types, cadences, history, events, ranked, grouped;
const seed = () => ({
  tab: 0,
  p: "",
  q: "",
  f: [],
  freq: [],
  st: "Active",
  day: today,
  detail: -1,
  run: -1,
});
const s = seed();
const positions = [0, 0, 0, 0, 0];
const ui = {
  dialog: "",
  draft: null,
  returnPos: 0,
  lastFocus: null,
  mainSearch: "",
  type: "",
  typeQuery: "",
  typeFreq: [],
  typePos: 0,
  timeline: [],
  details: [[], [], [], [], []],
};
const isMatch = (t, state = s) =>
  (!state.p || state.p === t.project) &&
  (!state.f.length || state.f.some((x) => t.workflows.includes(x))) &&
  (!state.freq.length || state.freq.includes(t.frequency)) &&
  (!state.q ||
    state.q
      .toLowerCase()
      .trim()
      .split(/ +/)
      .every((x) =>
        [t.name, t.project, t.repo, t.note, t.schedule, t.mode, ...t.workflows]
          .join(" ")
          .toLowerCase()
          .includes(x),
      ));
const active = (t, st = s.st) =>
  st === "All" ||
  (st === "Paused" ? t.status === "Paused" : t.status !== "Paused");
const sort = (a, b) =>
  (a.nextRun || "z").localeCompare(b.nextRun || "z") ||
  a.name.localeCompare(b.name);
const filtered = (state = s) =>
  data.filter((t) => isMatch(t, state)).sort(sort);
const group = (p) => data.filter((t) => t.project === p);
export function rebuild() {
  projects = unique(data.map((t) => t.project)).sort();
  types = unique(data.flatMap((t) => t.workflows)).sort();
  cadences = unique(data.map((t) => t.frequency)).sort();
  history = data
    .flatMap((t) =>
      t.runs.map((r, j) => ({ t, v: r.time, r, j, cls: "", code: "Run" })),
    )
    .sort((a, b) => b.v.localeCompare(a.v));
  events = [...history];
  for (const t of data) {
    if (t.lastRun && !t.runs.length)
      events.push({ t, v: t.lastRun, cls: "", code: "Last run" });
    if (!t.nextRun) continue;
    events.push({ t, v: t.nextRun, cls: "future", code: "Next" });
  }
  events.sort((a, b) => a.v.localeCompare(b.v));
  ranked = projects
    .slice()
    .sort(
      (a, b) =>
        group(b).filter((t) => t.nextRun).length -
          group(a).filter((t) => t.nextRun).length ||
        group(b).length - group(a).length,
    );
  grouped = unique([...(snapshot.order || []), ...ranked]).sort(
    (a, b) =>
      Number(group(b).some((t) => t.nextRun)) -
      Number(group(a).some((t) => t.nextRun)),
  );
}
rebuild();
const filters = () => [...s.f, ...s.freq];
function resetPositions() {
  positions.fill(0);
  ui.details = [[], [], [], [], []];
  ui.timeline = [];
}
export {
  events,
  s,
  filters,
  history,
  ui,
  group,
  sort,
  grouped,
  resetPositions,
  seed,
  positions,
  active,
  filtered,
  projects,
  ranked,
  isMatch,
  unique,
  types,
  cadences,
};
