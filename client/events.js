import { host, pick, body, shade, sheet } from "./dom.js";
import { ui, s, resetPositions } from "./state.js";
import { projectPicker, dismiss, openSheet, updateCount } from "./sheet.js";
import { icons } from "./markup.js";
import { drawBody } from "./render.js";
import { announce, navigate } from "./navigation.js";
host.addEventListener("input", (e) => {
  if (e.target.tagName !== "INPUT") return;
  if (ui.dialog === "choose") {
    pick(".sheetBody").innerHTML = projectPicker(e.target.value);
    icons();
    pick(".sheetCount").textContent =
      pick(".sheetBody").querySelectorAll("button").length + " choices";
    return;
  }
  if (s.tab === 4) {
    ui.typeQuery = e.target.value;
    drawBody();
    body.scrollTop = 0;
    announce();
    return;
  }
  if (s.tab === 0) ui.mainSearch = e.target.value;
  else s.q = e.target.value;
  resetPositions();
  drawBody();
  body.scrollTop = 0;
  announce();
});

host.addEventListener("click", (e) => {
  if (e.target === shade) {
    dismiss(true);
    return;
  }
  const el = e.target.closest("button[data-do]");
  if (!el) return;
  const k = el.dataset.do,
    v = el.dataset.val;
  if (["filters", "choose", "month"].includes(k)) {
    ui.lastFocus = el;
    ui.draft = {
      ...s,
      f: [...s.f],
      freq: [...(s.tab === 4 ? ui.typeFreq : s.freq)],
    };
    openSheet(k);
    return;
  }
  if (k === "close") {
    dismiss(true);
    return;
  }
  if (k === "clear") {
    ui.draft.f = [];
    ui.draft.freq = [];
    sheet
      .querySelectorAll(".chip")
      .forEach((b) => b.setAttribute("aria-pressed", "false"));
    updateCount();
    return;
  }
  if (k === "f" || k === "freq") {
    const arr = ui.draft[k];
    if (arr.includes(v)) arr.splice(arr.indexOf(v), 1);
    else arr.push(v);
    el.setAttribute("aria-pressed", String(arr.includes(v)));
    updateCount();
    return;
  }
  if (k === "apply" && s.tab === 4) ui.typeFreq = ui.draft.freq;
  else if (k === "apply") {
    s.f = ui.draft.f;
    s.freq = ui.draft.freq;
    resetPositions();
  }
  if (ui.dialog) dismiss();
  navigate(k, v);
});
host.addEventListener("keydown", (e) => {
  if (e.key === "Enter" && e.target.matches('input[type="search"]')) {
    e.preventDefault();
    e.target.blur();
    return;
  }
  if (!ui.dialog && e.key === "Escape" && s.detail >= 0) {
    e.preventDefault();
    pick("[data-do=back]").click();
    return;
  }
  if (!ui.dialog) return;
  if (e.key === "Escape") {
    e.preventDefault();
    dismiss(true);
  }
  if (e.key === "Tab") {
    const nodes = [...sheet.querySelectorAll("button,input")],
      first = nodes[0],
      last = nodes.at(-1);
    if (e.shiftKey && document.activeElement === first) {
      e.preventDefault();
      last.focus();
    }
    if (!e.shiftKey && document.activeElement === last) {
      e.preventDefault();
      first.focus();
    }
  }
});
