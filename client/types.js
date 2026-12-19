import { data } from "./dom.js";
import { ui, types, unique, sort } from "./state.js";
import { row } from "./directory.js";
import {
  btn,
  box,
  ico,
  section,
  no,
  pair,
  chevron,
  findbar,
  esc,
  label,
} from "./markup.js";

const designs = new Map([
  ["Dependabot", ["package-check", "sky"]],
  ["Sentry", ["triangle-alert", "orange1"]],
  ["Issues", ["circle-dot", "purple"]],
  ["PR & CI", ["git-pull-request", "acc"]],
  ["Monitoring", ["activity", "sky"]],
  ["Analytics", ["chart-line", "purple"]],
  ["Deploys", ["rocket", "acc"]],
  ["SEO", ["search", "gold"]],
  ["Audits", ["list-checks", "orange1"]],
  ["Reminders", ["clock", "purple"]],
  ["Recruiting", ["briefcase", "sky"]],
]);
function workflowRow(type) {
  const matches = data.filter((t) => t.workflows.includes(type));
  const count = unique(matches.map((t) => t.project)).length;
  const [icon, color] = designs.get(type) ?? ["layers", "acc"];
  const subtitle =
    count +
    (count === 1 ? " project" : " projects") +
    " · " +
    matches.filter((t) => t.nextRun).length +
    " scheduled";
  return btn(
    "type",
    '<span class="badge" style="--t:var(--' +
      color +
      ')">' +
      ico(icon) +
      "</span>" +
      pair(type, subtitle) +
      '<span class="typeTotal">' +
      matches.length +
      "</span>" +
      chevron,
    "row",
    type,
  );
}
export function typeMatches(freq = ui.typeFreq) {
  return data
    .filter(
      (t) =>
        t.workflows.includes(ui.type) &&
        (!freq.length || freq.includes(t.frequency)),
    )
    .sort(sort);
}
export function typeView() {
  if (!ui.type) {
    const ordered = unique([...designs.keys(), ...types]).filter(
      (type) =>
        types.includes(type) &&
        type.toLowerCase().includes(ui.typeQuery.trim().toLowerCase()),
    );
    return ordered.length
      ? section("Workflow types · " + ordered.length) +
          box(ordered.map(workflowRow).join("")) +
          '<p class="quiet">An automation can have more than one type.</p>'
      : no("No matching types");
  }
  const list = typeMatches();
  if (!list.length)
    return no("No matching tasks", btn("resetType", "Clear filters"));
  const projects = unique(list.map((t) => t.project));
  return projects
    .map((name) => {
      const items = list.filter((t) => t.project === name);
      return (
        section(name + " · " + items.length) +
        box(items.map((t) => row(t, true)).join(""))
      );
    })
    .join("");
}
export function typeHeader() {
  if (!ui.type)
    return (
      '<div class="bar"><h2>Types</h2><small>All projects</small></div>' +
      findbar("Find a type", ui.typeQuery)
    );
  return (
    '<div class="bar">' +
    btn(
      "typeBack",
      ico("chevron-left") + "Types",
      "scope",
      ui.type,
      label("Back to Types"),
    ) +
    btn(
      "filters",
      ico("sliders-horizontal"),
      "round " + (ui.typeFreq.length ? "on" : ""),
      "",
      label("Filter frequency"),
    ) +
    "</div><h2>" +
    esc(ui.type) +
    "</h2>" +
    (ui.typeFreq.length
      ? '<div class="choices">' +
        ui.typeFreq
          .map((f) =>
            btn(
              "removeType",
              esc(f) + ico("x"),
              "chip remove",
              f,
              label("Remove " + f),
            ),
          )
          .join("") +
        "</div>"
      : "")
  );
}
