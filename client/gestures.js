import { sheet, host, app, body } from "./dom.js";
import { reduced } from "./motion.js";
import { dismiss } from "./sheet.js";
let drag = null,
  blockTap = 0;
function stopDrag() {
  if (drag?.vertical) {
    const from = sheet.style.transform;
    sheet.style.transform = "";
    if (from && !reduced())
      sheet.animate?.([{ transform: from }, { transform: "none" }], {
        duration: 150,
        easing: "ease-out",
      });
  }
  drag = null;
}
host.addEventListener("pointerdown", (e) => {
  blockTap = 0;
  if (drag || !e.isPrimary) {
    stopDrag();
    return;
  }
  if (e.button !== 0 || e.target.closest(".sheetHead button,.search")) return;
  const zone = e.target.closest(".week,.sheetHead");
  if (!zone) return;
  const bounds = app.getBoundingClientRect();
  if (e.clientX < bounds.left + 22 || e.clientX > bounds.right - 22) return;
  drag = {
    id: e.pointerId,
    x: e.clientX,
    y: e.clientY,
    vertical: zone.matches(".sheetHead"),
    zone,
    locked: false,
  };
});
host.addEventListener("pointermove", (e) => {
  if (!drag || e.pointerId !== drag.id) return;
  const dx = e.clientX - drag.x,
    dy = e.clientY - drag.y;
  const primary = drag.vertical ? dy : Math.abs(dx),
    other = drag.vertical ? Math.abs(dx) : Math.abs(dy);
  if (!drag.locked) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) < 9) return;
    if (primary < other * 1.4) {
      stopDrag();
      return;
    }
    drag.locked = true;
    drag.zone.setPointerCapture?.(drag.id);
  }
  if (drag.vertical && !reduced())
    sheet.style.transform = "translateY(" + Math.max(0, dy) + "px)";
});
host.addEventListener("pointercancel", stopDrag);
host.addEventListener("pointerup", (e) => {
  if (!drag || e.pointerId !== drag.id) return;
  const dx = e.clientX - drag.x,
    dy = e.clientY - drag.y;
  if (!drag.locked) {
    stopDrag();
    return;
  }
  blockTap = performance.now() + 380;
  if (drag.vertical && dy > 64 && dy > Math.abs(dx) * 1.3) {
    drag = null;
    dismiss(true);
    return;
  }
  if (
    !drag.vertical &&
    Math.abs(dx) > 45 &&
    Math.abs(dx) > Math.abs(dy) * 1.4
  ) {
    drag = null;
    const direction = dx < 0 ? "7" : "-7";
    body
      .querySelector('[data-do="week"][data-val="' + direction + '"]')
      ?.click();
    return;
  }
  stopDrag();
});
host.addEventListener(
  "click",
  (e) => {
    if (e.detail > 0 && performance.now() < blockTap) {
      e.preventDefault();
      e.stopImmediatePropagation();
    }
  },
  true,
);
