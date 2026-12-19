import { group, sort, s, grouped, ui } from "./state.js";
import {
  btn,
  badge,
  pair,
  ico,
  chevron,
  esc,
  section,
  box,
  no,
} from "./markup.js";
import { day, today, dateLabel, when, stamp } from "./calendar.js";
import { data } from "./dom.js";
function projectRow(p) {
  const a = group(p),
    n = a.filter((t) => t.nextRun).length,
    paused = a.filter((t) => t.status === "Paused").length,
    next = a.slice().sort(sort)[0].nextRun;
  return btn(
    "project",
    badge(p) +
      pair(
        p,
        n ? n + " scheduled · " + paused + " paused" : paused + " paused",
        a.some((t) => !t.nextRun && t.status !== "Paused")
          ? '<small class="warn">' +
              ico("clock-alert") +
              "No next run · " +
              a.filter((t) => !t.nextRun && t.status !== "Paused").length +
              "</small>"
          : "",
      ) +
      '<span class="n">' +
      (next
        ? (day(next) === today ? "Today" : dateLabel(next)) +
          "<small>" +
          when(next) +
          "</small>"
        : "") +
      "</span>" +
      chevron,
    "row",
    p,
  );
}
const row = (t, groupedByType = false) =>
  btn(
    "task",
    (!s.p && !groupedByType ? badge(t.project) : "") +
      pair(
        t.name,
        groupedByType
          ? t.schedule
          : (s.p ? t.workflows[0] : t.project) + " · " + t.schedule,
      ) +
      '<span class="n">' +
      (t.nextRun
        ? (day(t.nextRun) === today ? "Today" : dateLabel(t.nextRun)) +
          "<small>" +
          when(t.nextRun) +
          "</small>"
        : "<small>" + esc(t.status) + "</small>") +
      "</span>",
    "row",
    t.index,
  );
function runrow(e) {
  return btn(
    "result",
    '<span class="stack"><small>' +
      esc(e.t.project) +
      " · " +
      stamp(e.v) +
      "</small><b>" +
      esc(e.r.title || e.t.name) +
      "</b><small>" +
      esc(e.r.summary || e.r.status) +
      "</small></span>" +
      chevron,
    "row",
    e.t.index + "," + e.j,
  );
}
function directory() {
  const matches = grouped.filter((p) =>
    [p, ...group(p).map((t) => t.repo)]
      .join(" ")
      .toLowerCase()
      .includes(ui.mainSearch.trim().toLowerCase()),
  );
  const drawList = (title, arr) =>
    arr.length
      ? section(title + " · " + arr.length) + box(arr.map(projectRow).join(""))
      : "";
  return (
    (ui.mainSearch
      ? ""
      : section("Overview") +
        box(
          btn(
            "allTasks",
            '<span class="badge">' +
              ico("layers") +
              "</span>" +
              pair(
                "All automations",
                data.filter((t) => t.nextRun).length +
                  " scheduled · " +
                  data.filter((t) => t.status === "No next run").length +
                  " without a next run",
              ) +
              '<span class="n">' +
              data.length +
              "</span>" +
              chevron,
            "row",
          ),
        )) +
    (matches.length
      ? drawList(
          "Active",
          matches.filter((p) => group(p).some((t) => t.status !== "Paused")),
        ) +
        drawList(
          "Paused only",
          matches.filter((p) => !group(p).some((t) => t.status !== "Paused")),
        )
      : no(data.length ? "No matching project" : "No automations found"))
  );
}
export { runrow, row, directory };
