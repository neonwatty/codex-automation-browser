import "./swipe.js";
import { startRefresh } from "./refresh.js";
import { render } from "./render.js";
import { host } from "./dom.js";
import "./events.js";
import "./gestures.js";
render();
startRefresh();
const viewport = window.visualViewport;
function fitKeyboard() {
  if (!viewport || viewport.scale !== 1) return;
  const typing = document.activeElement?.tagName === "INPUT";
  host.style.setProperty(
    "--available",
    typing ? viewport.height + "px" : "100dvh",
  );
  host.style.setProperty(
    "--offset",
    typing ? viewport.offsetTop + "px" : "0px",
  );
  host.classList.toggle("typing", typing && viewport.height < 530);
}
viewport?.addEventListener("resize", fitKeyboard);
viewport?.addEventListener("scroll", fitKeyboard);
document.addEventListener("focusin", fitKeyboard);
document.addEventListener("focusout", fitKeyboard);
