import { filtered, s, ui, filters, projects } from "./state.js";
import { body, data, pane, head, nav } from "./dom.js";
import { typeView, typeHeader } from "./types.js";
import { directory } from "./directory.js";
import { summary, tasks } from "./project.js";
import { agenda, results } from "./agenda.js";
import {
  icons,
  btn,
  ico,
  esc,
  label,
  stateTag,
  tabs,
  findbar,
  pressed,
  tabico,
} from "./markup.js";
import { panelName, detail } from "./detail.js";
function drawBody() {
  const list = filtered();
  body.innerHTML =
    s.tab === 0 && !s.p
      ? directory()
      : [summary, tasks, agenda, results, typeView][s.tab](list);
  icons();
}
function backButton(inside) {
  const backName = panelName(ui.timeline.at(-2));
  return inside
    ? btn(
        "back",
        ico("chevron-left") + esc(backName),
        "scope",
        "",
        label("Back to " + backName),
      )
    : s.tab === 0 && s.p
      ? btn(
          "directory",
          ico("chevron-left") + "Projects",
          "scope",
          "",
          label("Back to Projects"),
        )
      : s.tab
        ? btn(
            "choose",
            esc(s.p || "All projects") + ico("chevron-down"),
            "scope",
          )
        : "";
}
function chipsForView() {
  const chips = filters().map((f) =>
    btn("remove", esc(f) + ico("x"), "chip remove", f, label("Remove " + f)),
  );
  if (s.q && s.tab !== 1)
    chips.unshift(
      btn(
        "noquery",
        esc(s.q) + ico("x"),
        "chip remove",
        "",
        label("Clear keyword"),
      ),
    );
  return chips;
}
function headerMarkup(inside, dir, scoped) {
  if (!inside && s.tab === 4) return typeHeader();
  const chips = chipsForView(),
    top = backButton(inside);
  return inside
    ? '<div class="bar">' +
        top +
        (s.run === -1
          ? stateTag(data[s.detail])
          : s.run >= 0
            ? "<small>Run details</small>"
            : "") +
        "</div>"
    : '<div class="bar">' +
        (top || "<h2>Projects</h2>") +
        (scoped
          ? btn(
              "filters",
              ico("sliders-horizontal"),
              "round " + (filters().length ? "on" : ""),
              "",
              label(
                "Filters" +
                  (filters().length
                    ? ", " + filters().length + " selected"
                    : ""),
              ),
            )
          : "<small>" + projects.length + " groups</small>") +
        "</div>" +
        (s.tab ? "<h2>" + tabs[s.tab] + "</h2>" : "") +
        (dir
          ? findbar("Find a project", ui.mainSearch)
          : s.tab === 1
            ? findbar("Search tasks and topics", s.q)
            : "") +
        (scoped && chips.length
          ? '<div class="choices" style="margin-top:8px">' +
            chips.slice(0, 2).join("") +
            (chips.length > 2
              ? btn(
                  "filters",
                  "+" + (chips.length - 2),
                  "chip",
                  "",
                  label("Filters, " + (chips.length - 2) + " more applied"),
                )
              : "") +
            "</div>"
          : "") +
        (s.tab === 1
          ? '<div class="switch">' +
            ["Active", "Paused", "All"]
              .map((st) => btn("status", st, "", st, pressed(st === s.st)))
              .join("") +
            "</div>"
          : "");
}
function render(pos = 0) {
  const dir = !s.tab && !s.p,
    inside = !!data[s.detail],
    scoped = !!s.p || !!s.tab;
  pane.classList.toggle("reading", inside);
  head.innerHTML = headerMarkup(inside, dir, scoped);
  nav.innerHTML = [0, 4, 1, 2, 3]
    .map((i) =>
      btn(
        "tab",
        ico(tabico[i]) + tabs[i],
        "",
        i,
        i === s.tab ? 'aria-current="page"' : "",
      ),
    )
    .join("");
  if (inside) {
    body.innerHTML = detail();
    icons();
  } else drawBody();
  body.scrollTop = pos;
}
export { drawBody, render };
