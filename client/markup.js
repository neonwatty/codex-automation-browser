import { snapshot } from "./dom.js";
import {
  createIcons,
  Sprout,
  Radio,
  Palette,
  Send,
  Waves,
  Hammer,
  ChevronLeft,
  ChevronRight,
  ChevronDown,
  ClockAlert,
  Clock,
  Check,
  History,
  Layers,
  ListChecks,
  SlidersHorizontal,
  X,
  Folders,
  Folder,
  FileText,
  Search,
  CalendarDays,
  Inbox,
  CirclePause,
  Workflow,
  Bug,
  Globe,
  AudioLines,
  Armchair,
  Play,
  Wrench,
  Briefcase,
  PenLine,
  GraduationCap,
  ChartLine,
  RefreshCw,
  PackageCheck,
  TriangleAlert,
  CircleDot,
  GitPullRequest,
  Activity,
  Rocket,
} from "lucide";
const glyphs = {
  Sprout,
  Radio,
  Palette,
  Send,
  Waves,
  Hammer,
  ChevronLeft,
  ChevronRight,
  ChevronDown,
  ClockAlert,
  Clock,
  Check,
  History,
  Layers,
  ListChecks,
  SlidersHorizontal,
  X,
  Folders,
  Folder,
  FileText,
  Search,
  CalendarDays,
  Inbox,
  CirclePause,
  Workflow,
  Bug,
  Globe,
  AudioLines,
  Armchair,
  Play,
  Wrench,
  Briefcase,
  PenLine,
  GraduationCap,
  ChartLine,
  RefreshCw,
  PackageCheck,
  TriangleAlert,
  CircleDot,
  GitPullRequest,
  Activity,
  Rocket,
};
function icons() {
  createIcons({ icons: glyphs, attrs: { width: 19, height: 19 } });
}
const ico = (k) => '<i data-lucide="' + k + '" aria-hidden="true"></i>';
const esc = (t) =>
  String(t)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
const btn = (a, x, c = "", v = "", attr = "") =>
  '<button type="button" data-do="' +
  a +
  '" data-val="' +
  esc(v) +
  '" class="' +
  c +
  '" ' +
  attr +
  ">" +
  x +
  "</button>";
const label = (t) => 'aria-label="' + esc(t) + '"',
  pressed = (b) => 'aria-pressed="' + !!b + '"';
const badge = (p) => {
  const symbols = snapshot.icons;
  const [ic, color] = Object.hasOwn(symbols, p)
    ? symbols[p]
    : ["folder", "acc"];
  return (
    '<span class="badge" style="--t:var(--' +
    color +
    ')">' +
    ico(ic) +
    "</span>"
  );
};
const pair = (title, sub, extra = "") =>
  '<span class="stack"><b>' +
  esc(title) +
  "</b><small>" +
  esc(sub) +
  "</small>" +
  extra +
  "</span>";
const section = (t, link = "") =>
  '<div class="bar section"><span>' + esc(t) + "</span>" + link + "</div>";
const box = (x) => '<div class="box">' + x + "</div>";
const chevron = ico("chevron-right"),
  tabs = ["Projects", "Tasks", "Agenda", "Results", "Types"],
  tabico = ["folders", "list-checks", "calendar-days", "history", "layers"];
const no = (what, link = "") =>
  '<div class="empty">' +
  ico("search") +
  "<b>" +
  what +
  "</b>" +
  link +
  "</div>";
const findbar = (txt, value = "") =>
  '<label class="search">' +
  ico("search") +
  '<input type="search" enterkeyhint="search" autocapitalize="none" autocomplete="off" spellcheck="false" placeholder="' +
  txt +
  '" aria-label="' +
  txt +
  '" value="' +
  esc(value) +
  '" maxlength="80"></label>';
const blockWrap = (x) => (x ? '<div class="groupBlock">' + x + "</div>" : "");
const linkRow = (action, icon, title, v = "", count = "", more = "") =>
  btn(
    action,
    ico(icon) +
      "<span>" +
      esc(title) +
      "</span>" +
      (count !== "" ? "<small>" + esc(count) + "</small>" : "") +
      chevron,
    "linkrow " + more,
    v,
  );
const fact = (k, v) =>
  v
    ? '<div class="info"><span>' + esc(k) + "</span><b>" + esc(v) + "</b></div>"
    : "";
const story = (title, sub = "", pre = "") =>
  '<div class="story">' +
  (pre ? "<small>" + esc(pre) + "</small>" : "") +
  "<h2>" +
  esc(title) +
  "</h2>" +
  (sub ? "<p>" + esc(sub) + "</p>" : "") +
  "</div>";
const stateTag = (t) =>
  '<span class="state ' +
  (t.nextRun ? "" : t.status === "Paused" ? "paused" : "unknown") +
  '">' +
  ico(
    t.nextRun
      ? "clock"
      : t.status === "Paused"
        ? "circle-pause"
        : "clock-alert",
  ) +
  esc(t.status) +
  "</span>";
const single = (action, title, sub, value) =>
  btn(action, pair(title, sub) + chevron, "single", value);
export {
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
  tabs,
  single,
  story,
  fact,
  blockWrap,
  linkRow,
  badge,
  icons,
  stateTag,
  findbar,
  tabico,
};
