import { filters, s, history, active } from "./state.js";
import {
  section,
  box,
  badge,
  esc,
  no,
  btn,
  single,
  linkRow,
  blockWrap,
} from "./markup.js";
import { row } from "./directory.js";
import { briefStamp } from "./calendar.js";
function matchingTasks(list) {
  if (filters().length || s.q) {
    const scheduled = list.filter((t) => t.nextRun),
      other = list.filter((t) => t.status === "No next run"),
      paused = list.filter((t) => t.status === "Paused");
    const block = (label, items) =>
      items.length
        ? section(label + " · " + items.length) +
          box(items.map((t) => row(t)).join(""))
        : "";
    return (
      '<div class="hero">' +
      badge(s.p) +
      "<div><h2>" +
      esc(s.p) +
      "</h2><small>" +
      list.length +
      (list.length === 1 ? " matching task" : " matching tasks") +
      "</small></div></div>" +
      (list.length
        ? block("Scheduled", scheduled) +
          block("No next run", other) +
          block("Paused", paused)
        : no("No matching tasks", btn("reset", "Clear filters")))
    );
  }
}
function summary(list) {
  if (filters().length || s.q) return matchingTasks(list);
  const missing = list.filter((t) => t.status === "No next run"),
    planned = list.filter((t) => t.nextRun),
    log = history.filter((e) => list.includes(e.t));
  const paused = list.filter((t) => t.status === "Paused").length;
  const status = [
    planned.length && planned.length + " scheduled",
    paused && paused + " paused",
  ]
    .filter(Boolean)
    .join(" · ");
  const intro =
    '<div class="hero">' +
    badge(s.p) +
    "<div><h2>" +
    esc(s.p) +
    "</h2><small>" +
    esc(status) +
    "</small></div></div>";
  return intro + projectLinks(list, planned, log, missing);
}
function projectLinks(list, planned, log, missing) {
  const upcoming = planned.length
    ? section("Up next") +
      single(
        "task",
        planned[0].name,
        briefStamp(planned[0].nextRun),
        planned[0].index,
      )
    : "";
  const recent = log[0]
    ? section("Latest result") +
      single(
        "task",
        log[0].r.title || log[0].t.name,
        briefStamp(log[0].v),
        log[0].t.index,
      )
    : "";
  const notice = missing
    .map((t) =>
      linkRow(
        "task",
        "clock-alert",
        missing.length > 1 ? t.name + " · No next run" : "No next run",
        t.index,
        "",
        "notice",
      ),
    )
    .join("");
  return (
    upcoming +
    recent +
    blockWrap(
      box(
        linkRow(
          "library",
          "list-checks",
          "All automations",
          "All",
          list.length,
        ) +
          notice +
          linkRow("tab", "calendar-days", "Upcoming schedule", 2) +
          (log.length
            ? linkRow("tab", "history", "Run history", 3, log.length)
            : ""),
      ),
    )
  );
}
function tasks(list) {
  const rows = list.filter((t) => active(t));
  return (
    section(
      (s.st === "All" ? "All tasks" : s.st + " tasks") + " · " + rows.length,
    ) +
    (rows.length
      ? box(rows.map((t) => row(t)).join(""))
      : no(
          s.st === "All"
            ? "No matching tasks"
            : "No matching " + s.st.toLowerCase() + " tasks",
          list.length
            ? btn(
                "library",
                "Show " +
                  list.length +
                  " " +
                  (s.st === "Active" ? "paused" : "active") +
                  (list.length === 1 ? " task" : " tasks"),
                "",
                s.st === "Active" ? "Paused" : "Active",
              )
            : btn("reset", "Clear filters"),
        ))
  );
}
export { summary, tasks };
