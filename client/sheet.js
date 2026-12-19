import {
  ranked,
  projects,
  s,
  group,
  filtered,
  ui,
  active,
  history,
  events,
  isMatch,
  unique,
  types,
  cadences,
} from "./state.js";
import {
  ico,
  no,
  box,
  btn,
  pair,
  pressed,
  badge,
  chevron,
  esc,
  section,
  findbar,
  icons,
} from "./markup.js";
import { day, dateLabel, toD } from "./calendar.js";
import { pick, sheet, pane, shade } from "./dom.js";
import { move, reduced } from "./motion.js";
function projectPicker(q = "") {
  const matches = ranked.filter((p) =>
    p.toLowerCase().includes(q.toLowerCase()),
  );
  const check = (sel) => (sel ? ico("check") : "");
  return q && !matches.length
    ? no("No matching projects")
    : box(
        (q
          ? ""
          : btn(
              "selectProject",
              pair(
                "All projects",
                "Search across all " + projects.length + " groups",
              ) + check(!s.p),
              "row",
              "",
              pressed(!s.p),
            )) +
          matches
            .map((p) =>
              btn(
                "selectProject",
                badge(p) +
                  pair(
                    p,
                    group(p).length +
                      (group(p).length === 1 ? " task" : " tasks"),
                  ) +
                  check(s.p === p),
                "row",
                p,
                pressed(s.p === p),
              ),
            )
            .join(""),
      );
}
import { typeMatches } from "./types.js";
function updateCount() {
  const list = s.tab === 4 ? typeMatches(ui.draft.freq) : filtered(ui.draft);
  const n =
    s.tab === 1
      ? list.filter((t) => active(t)).length
      : s.tab === 3
        ? history.filter((e) => list.includes(e.t)).length
        : s.tab === 2
          ? events.filter((e) => list.includes(e.t) && day(e.v) === s.day)
              .length
          : list.length;
  const word = s.tab === 3 ? "runs" : s.tab === 2 ? "entries" : "tasks",
    ok = pick(".confirm");
  ok.textContent =
    "Show " +
    n +
    " " +
    (n === 1 ? (word === "entries" ? "entry" : word.slice(0, -1)) : word) +
    (s.tab === 2 ? " on " + dateLabel(s.day) : "");
}
function monthOptions() {
  const es = events.filter((e) => isMatch(e.t)),
    ms = unique(es.map((e) => e.v.slice(0, 7)));
  return ms.length
    ? box(
        ms
          .map((m) =>
            btn(
              "day",
              pair(
                toD(m + "-01").toLocaleDateString("en-US", {
                  month: "long",
                  year: "numeric",
                  timeZone: "UTC",
                }),
                es.filter((e) => e.v.startsWith(m)).length + " entries",
              ) + chevron,
              "row",
              day(es.find((e) => e.v.startsWith(m)).v),
            ),
          )
          .join(""),
      )
    : no("No matching months", btn("reset", "Clear filters"));
}
function openSheet(mode) {
  sheet.style.transform = "";
  ui.dialog = mode;
  pane.inert = true;
  shade.hidden = false;
  const isF = mode === "filters",
    isP = mode === "choose";
  const title = isF ? "Filters" : isP ? "Choose project" : "Jump to month";
  let markup;
  if (isF) {
    const groupBtns = (key, items) =>
      '<div class="choices">' +
      items
        .map((x) =>
          btn(key, esc(x), "chip", x, pressed(ui.draft[key].includes(x))),
        )
        .join("") +
      "</div>";
    markup =
      (s.tab === 4 ? "" : section("Workflow type") + groupBtns("f", types)) +
      section("Frequency") +
      groupBtns("freq", cadences) +
      (s.tab === 4
        ? ""
        : '<p class="quiet">Match any selected type and any selected frequency. Filters follow you across Projects, Tasks, Agenda and Results.</p>');
  } else if (isP) markup = projectPicker();
  else markup = monthOptions();
  sheet.innerHTML =
    '<div class="sheetHead"><div class="grip" aria-hidden="true"></div><div class="bar">' +
    btn("close", "Cancel") +
    '<h3 id="sheet-title">' +
    title +
    "</h3>" +
    (isF ? btn("clear", "Reset") : '<span style="width:52px"></span>') +
    "</div>" +
    (isP
      ? findbar("Search projects") +
        '<span class="spoken sheetCount" role="status"></span>'
      : "") +
    '</div><div class="sheetBody" style="padding-top:10px">' +
    markup +
    "</div>" +
    (isF
      ? '<div class="sheetFoot">' +
        btn("apply", "", "confirm", "", 'aria-live="polite"') +
        "</div>"
      : "");
  if (isF) updateCount();
  icons();
  sheet.querySelector("button").focus({ preventScroll: true });
  move(sheet, "translateY(45%)", 210);
  move(shade, "none", 150);
}
function dismiss(animate = false) {
  if (!ui.dialog) return;
  const close = () => {
    ui.dialog = "";
    shade.hidden = true;
    pane.inert = false;
    sheet.innerHTML = "";
    sheet.style.transform = "";
    ui.lastFocus?.focus({ preventScroll: true });
    shade.style.pointerEvents = "";
  };
  if (!animate || reduced() || !sheet.animate) {
    close();
    return;
  }
  if (shade.style.pointerEvents === "none") return;
  shade.style.pointerEvents = "none";
  sheet
    .animate(
      [
        { transform: sheet.style.transform || "none" },
        { transform: "translateY(100%)" },
      ],
      { duration: 160, easing: "ease-in", fill: "forwards" },
    )
    .finished.then(() => {
      sheet.getAnimations().forEach((a) => a.cancel());
      close();
    })
    .catch(close);
}
export { projectPicker, dismiss, openSheet, updateCount };
