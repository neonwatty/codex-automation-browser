import { add, dayName, day, dateLabel, when, toD, today } from "./calendar.js";
import {
  btn,
  pressed,
  label,
  pair,
  chevron,
  ico,
  section,
  box,
  no,
  esc,
} from "./markup.js";
import { events, s, filters, history } from "./state.js";
import { snapshot, data } from "./dom.js";
import { runrow } from "./directory.js";
function weekDays(ev, d, start) {
  return Array.from({ length: 7 }, (_, i) => {
    const a = add(start, i);
    return btn(
      "day",
      "<small>" +
        dayName(a).slice(0, 2) +
        "</small><b>" +
        Number(a.slice(8)) +
        '</b><i class="' +
        (ev.some((e) => day(e.v) === a) ? "has" : "") +
        '"></i>',
      "",
      a,
      pressed(a === d) +
        " " +
        label(
          dayName(a) +
            ", " +
            dateLabel(a) +
            ", " +
            ev.filter((e) => day(e.v) === a).length +
            " entries",
        ),
    );
  }).join("");
}
function agendaRows(on) {
  return on
    .map((e) =>
      btn(
        e.r ? "result" : "task",
        '<span class="when">' +
          when(e.v).split(" ")[0] +
          "<small>" +
          when(e.v).split(" ")[1] +
          "</small></span>" +
          pair(
            e.r?.title || e.t.name,
            e.t.project +
              " · " +
              (e.code === "Next"
                ? "Planned start"
                : e.code === "Run"
                  ? "Recorded"
                  : e.code),
          ) +
          chevron,
        "row",
        e.r ? e.t.index + "," + e.j : e.t.index,
      ),
    )
    .join("");
}
function agenda(list) {
  const ev = events.filter((e) => list.includes(e.t)),
    d = s.day,
    start = add(d, -((toD(d).getUTCDay() + 6) % 7)),
    on = ev.filter((e) => day(e.v) === d);
  const next = ev.find((e) => day(e.v) > d),
    previous = ev.filter((e) => day(e.v) < d).at(-1);
  const toEvent = next || previous;
  const rows = agendaRows(on),
    strip = weekDays(ev, d, start);
  return (
    '<div class="bar weekhead">' +
    btn("week", ico("chevron-left"), "", "-7", label("Previous week")) +
    btn(
      "month",
      toD(d).toLocaleDateString("en-US", {
        month: "long",
        year: "numeric",
        timeZone: "UTC",
      }) +
        " " +
        ico("chevron-down"),
      "scope",
    ) +
    btn("week", ico("chevron-right"), "", "7", label("Next week")) +
    '</div><div class="week">' +
    strip +
    "</div>" +
    section(dayName(d) + ", " + dateLabel(d), btn("day", "Today", "", today)) +
    (rows
      ? box(rows)
      : no(
          "No entries on this date",
          toEvent
            ? btn("day", "Jump to " + dateLabel(toEvent.v), "", day(toEvent.v))
            : filters().length || s.q
              ? btn("reset", "Clear filters")
              : btn("choose", "Switch project"),
        )) +
    '<p class="quiet">' +
    esc(snapshot.zone) +
    " · Dots mark dates with entries. Only recorded activity and known next runs are shown.</p>"
  );
}
function results(list) {
  const logs = history.filter((e) => list.includes(e.t));
  return (
    section(logs.length + " recorded runs") +
    (logs.length
      ? box(logs.map(runrow).join(""))
      : no("No run records here", btn("allresults", "See all results"))) +
    '<div class="quiet">Run records are available for ' +
    data.filter((t) => t.runs.length).length +
    " tasks. Missing history does not mean a task never ran.</div>"
  );
}
export { agenda, results };
