import { body, head, host, pick, snapshot } from "./dom.js";
import { reduced, move } from "./motion.js";

let gesture;
let suppressUntil = 0;
const hint = document.createElement("div");
hint.className = "pullHint";
hint.hidden = true;
hint.setAttribute("aria-hidden", "true");
body.before(hint);

function reset() {
  const from = body.style.transform;
  body.style.transform = "";
  hint.hidden = true;
  gesture = null;
  if (from) move(body, from, 145);
}
body.addEventListener(
  "touchstart",
  (event) => {
    if (gesture) reset();
    if (event.touches.length !== 1 || event.target.closest(".week,input"))
      return;
    const { clientX: x, clientY: y } = event.touches[0];
    const back = head.querySelector(
      "[data-do=back],[data-do=typeBack],[data-do=directory]",
    );
    const fromEdge = x - body.getBoundingClientRect().left;
    const canPull =
      snapshot.live && body.scrollTop <= 0 && !pick(".refresh")?.disabled;
    if (fromEdge < 23 || (!canPull && !back)) return;
    gesture = { x, y, back, canPull, axis: "", amount: 0 };
  },
  { passive: true },
);

body.addEventListener(
  "touchmove",
  (event) => {
    if (!gesture) return;
    if (event.touches.length !== 1 || !event.cancelable) {
      reset();
      return;
    }
    const { clientX, clientY } = event.touches[0];
    const dx = clientX - gesture.x,
      dy = clientY - gesture.y;
    if (!gesture.axis) {
      if (Math.max(Math.abs(dx), Math.abs(dy)) < 6) return;
      if (gesture.back && dx > Math.abs(dy) * 1.5) gesture.axis = "X";
      else if (gesture.canPull && dy > Math.abs(dx) * 1.5) gesture.axis = "Y";
      else {
        reset();
        return;
      }
    }
    event.preventDefault();
    const pull = gesture.axis === "Y";
    gesture.amount = Math.max(0, pull ? dy : dx);
    if (pull) {
      hint.hidden = false;
      hint.textContent =
        gesture.amount >= 76 ? "Release to refresh" : "Pull to refresh";
    }
    if (!reduced()) {
      const amount = pull
        ? Math.min(60, gesture.amount * 0.55)
        : Math.min(body.clientWidth * 0.65, gesture.amount * 0.8);
      body.style.transform = "translate" + gesture.axis + "(" + amount + "px)";
    }
  },
  { passive: false },
);

body.addEventListener("touchcancel", reset);
body.addEventListener("touchend", () => {
  if (!gesture?.axis) {
    reset();
    return;
  }
  const { axis, amount, back } = gesture;
  suppressUntil = performance.now() + 350;
  if (axis === "X" && amount >= Math.min(100, body.clientWidth * 0.27)) {
    body.style.transform = "";
    reset();
    back.click();
  } else {
    reset();
    if (axis === "Y" && amount >= 76) pick(".refresh")?.click();
  }
});
host.addEventListener(
  "click",
  (event) => {
    if (event.detail > 0 && performance.now() < suppressUntil) {
      event.preventDefault();
      event.stopImmediatePropagation();
    }
  },
  true,
);
