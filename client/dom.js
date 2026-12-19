const host = document.getElementById("cpx26"),
  app = host.querySelector(".cx"),
  pick = (k) => app.querySelector(k),
  head = pick(".header"),
  body = pick(".scroll"),
  nav = pick("nav"),
  shade = pick(".shade"),
  sheet = pick(".sheet"),
  pane = pick(".pane"),
  snapshot = JSON.parse(document.getElementById("cx-data").textContent),
  data = snapshot.tasks;
pick(".meta span:last-child").textContent = snapshot.label;
export { snapshot, data, host, pick, body, shade, sheet, app, head, nav, pane };
