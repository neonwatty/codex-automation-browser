(() => {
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
  const unique = (arr) => [...new Set(arr)],
    projects = unique(data.map((t) => t.p)).sort(),
    types = unique(data.flatMap((t) => t.c)).sort(),
    cadences = unique(data.map((t) => t.f)).sort();
  const ico = (k) => '<i data-lucide="' + k + '" aria-hidden="true"></i>',
    icons = () => {
      if (globalThis.lucide)
        lucide.createIcons({ attrs: { width: 19, height: 19 } });
    };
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
  const when = (v) =>
    v
      ? (+v.slice(11, 13) % 12 || 12) +
        v.slice(13, 16) +
        (+v.slice(11, 13) > 11 ? " pm" : " am")
      : "—";
  const today = "2026-12-19",
    day = (v) => v.slice(0, 10),
    toD = (v) => new Date(day(v) + "T12:00:00Z"),
    iso = (d) => d.toISOString().slice(0, 10),
    add = (v, n) => iso(new Date(+toD(v) + 86400000 * n));
  const dateLabel = (v) =>
    v
      ? toD(v).toLocaleDateString("en-US", {
          month: "short",
          day: "numeric",
          year: v.slice(0, 4) === "2026" ? undefined : "numeric",
          timeZone: "UTC",
        })
      : "—";
  const stamp = (v) => (v ? dateLabel(v) + " · " + when(v) : "—"),
    dayName = (v) =>
      [
        "Sunday",
        "Monday",
        "Tuesday",
        "Wednesday",
        "Thursday",
        "Friday",
        "Saturday",
      ][toD(v).getUTCDay()];
  const history = data
    .flatMap((t) =>
      t.r.map((r, j) => ({ t, v: r[0], r, j, cls: "", code: "Run" })),
    )
    .sort((a, b) => b.v.localeCompare(a.v));
  const events = [...history];
  for (const t of data) {
    if (t.a && !t.r.length)
      events.push({ t, v: t.a, cls: "", code: "Last run" });
    if (!t.u) continue;
    events.push({ t, v: t.u, cls: "future", code: "Next" });
    if (!["Daily", "Weekly", "Weekdays", "Interval"].includes(t.f)) continue;
    let dt = new Date(t.u.replace(" ", "T") + ":00Z");
    for (let x = 1; x <= 60; x++) {
      dt = new Date(
        dt.getTime() +
          (t.f === "Interval" && t.l === "Every 4 hours"
            ? 4
            : t.f === "Weekly"
              ? 168
              : 24) *
            3600000,
      );
      const v = dt.toISOString().slice(0, 16).replace("T", " ");
      if (
        v >
        (t.f === "Interval" && t.l === "Every 4 hours"
          ? "2026-12-24 14:59"
          : "2026-12-31 23:59")
      )
        break;
      if (t.f === "Weekdays" && [0, 6].includes(dt.getUTCDay())) continue;
      events.push({ t, v, cls: "estimate", code: "Estimate" });
    }
  }
  events.sort((a, b) => a.v.localeCompare(b.v));

  const symbols = snapshot.icons;
  const badge = (p) => {
    const [ic, color] = symbols[p] || ["folder", "acc"];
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
    tabs = ["Projects", "Tasks", "Agenda", "Results"],
    tabico = ["folders", "list-checks", "calendar-days", "history"];
  const seed = () => ({
    tab: 0,
    p: "",
    q: "",
    f: [],
    freq: [],
    st: "Active",
    day: today,
    detail: -1,
    run: -1,
  });
  let s = seed(),
    dialog = "",
    draft,
    positions = [0, 0, 0, 0],
    returnPos = 0,
    lastFocus = null,
    mainSearch = "";
  const isMatch = (t, state = s) =>
    (!state.p || state.p === t.p) &&
    (!state.f.length || state.f.some((x) => t.c.includes(x))) &&
    (!state.freq.length || state.freq.includes(t.f)) &&
    (!state.q ||
      state.q
        .toLowerCase()
        .trim()
        .split(/ +/)
        .every((x) =>
          [t.n, t.p, t.repo, t.note, t.l, t.k, ...t.c]
            .join(" ")
            .toLowerCase()
            .includes(x),
        ));
  const active = (t, st = s.st) =>
    st === "All" || (st === "Paused" ? t.s === "Paused" : t.s !== "Paused");
  const sort = (a, b) =>
    (a.u || "z").localeCompare(b.u || "z") || a.n.localeCompare(b.n);
  const filtered = (state = s) =>
    data.filter((t) => isMatch(t, state)).sort(sort);
  const group = (p) => data.filter((t) => t.p === p);
  const ranked = projects
    .slice()
    .sort(
      (a, b) =>
        group(b).filter((t) => t.b).length -
          group(a).filter((t) => t.b).length ||
        group(b).length - group(a).length,
    );
  const grouped = unique([...(snapshot.order || []), ...ranked]).sort(
    (a, b) =>
      Number(group(b).some((t) => t.b)) - Number(group(a).some((t) => t.b)),
  );
  const filters = () => [...s.f, ...s.freq];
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
  function projectRow(p) {
    const a = group(p),
      n = a.filter((t) => t.b).length,
      paused = a.filter((t) => t.s === "Paused").length,
      next = a.slice().sort(sort)[0].u;
    return btn(
      "project",
      badge(p) +
        pair(
          p,
          n ? n + " scheduled · " + paused + " paused" : paused + " paused",
          a.some((t) => !t.u && t.s !== "Paused")
            ? '<small class="warn">' +
                ico("clock-alert") +
                "No next run · " +
                a.filter((t) => !t.u && t.s !== "Paused").length +
                "</small>"
            : "",
        ) +
        '<span class="n">' +
        (next
          ? (day(next) === today ? "Today" : dateLabel(next)) +
            "<small>" +
            when(next) +
            "</small>"
          : "") +
        "</span>" +
        chevron,
      "row",
      p,
    );
  }
  const row = (t) =>
    btn(
      "task",
      (!s.p ? badge(t.p) : "") +
        pair(t.n, (s.p ? t.c[0] : t.p) + " · " + t.l) +
        '<span class="n">' +
        (t.u
          ? (day(t.u) === today ? "Today" : dateLabel(t.u)) +
            "<small>" +
            when(t.u) +
            "</small>"
          : "<small>" + esc(t.s) + "</small>") +
        "</span>",
      "row",
      t.i,
    );
  function runrow(e) {
    return btn(
      "result",
      '<span class="stack"><small>' +
        esc(e.t.p) +
        " · " +
        stamp(e.v) +
        "</small><b>" +
        esc(e.r[1] || e.t.n) +
        "</b><small>" +
        esc(e.r[4] || e.r[2]) +
        "</small></span>" +
        chevron,
      "row",
      e.t.i + "," + e.j,
    );
  }
  function directory() {
    const matches = grouped.filter((p) =>
      [p, ...group(p).map((t) => t.repo)]
        .join(" ")
        .toLowerCase()
        .includes(mainSearch.trim().toLowerCase()),
    );
    const drawList = (title, arr) =>
      arr.length
        ? section(title + " · " + arr.length) +
          box(arr.map(projectRow).join(""))
        : "";
    return (
      (mainSearch
        ? ""
        : section("Overview") +
          box(
            btn(
              "allTasks",
              '<span class="badge">' +
                ico("layers") +
                "</span>" +
                pair(
                  "All automations",
                  data.filter((t) => t.u).length +
                    " scheduled · " +
                    data.filter((t) => t.s === "No next run").length +
                    " without a next run",
                ) +
                '<span class="n">' +
                data.length +
                "</span>" +
                chevron,
              "row",
            ),
          )) +
      (matches.length
        ? drawList(
            "Scheduled",
            matches.filter((p) => group(p).some((t) => t.b)),
          ) +
          drawList(
            "Paused only",
            matches.filter((p) => !group(p).some((t) => t.b)),
          )
        : no("No matching project"))
    );
  }
  function summary(list) {
    if (filters().length || s.q) {
      const scheduled = list.filter((t) => t.u),
        other = list.filter((t) => t.s === "No next run"),
        paused = list.filter((t) => t.s === "Paused");
      const block = (label, items) =>
        items.length
          ? section(label + " · " + items.length) + box(items.map(row).join(""))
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
    const missing = list.filter((t) => t.s === "No next run"),
      planned = list.filter((t) => t.b),
      log = history.filter((e) => list.includes(e.t));
    return (
      '<div class="hero">' +
      badge(s.p) +
      "<div><h2>" +
      esc(s.p) +
      "</h2><small>" +
      list.length +
      (list.length === 1 ? " task · " : " tasks · ") +
      planned.length +
      " scheduled</small></div></div>" +
      (missing.length
        ? section("No next run · " + missing.length) +
          box(missing.map(row).join(""))
        : "") +
      section("Coming up", btn("tab", "Agenda ›", "", 2)) +
      (planned.length
        ? box(planned.slice(0, 3).map(row).join(""))
        : '<p class="quiet">Nothing scheduled.</p>') +
      section("Recent results", btn("tab", "See all ›", "", 3)) +
      (log.length
        ? box(log.slice(0, 2).map(runrow).join(""))
        : '<p class="quiet">No linked run records here.</p>') +
      section("Task library") +
      box(
        ["Active", "Paused"]
          .map((st) =>
            btn(
              "library",
              pair(
                st + " tasks",
                list.filter((t) => active(t, st)).length + " in this view",
              ) + chevron,
              "row",
              st,
            ),
          )
          .join(""),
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
        ? box(rows.map(row).join(""))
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
  function agenda(list) {
    const ev = events.filter((e) => list.includes(e.t)),
      d = s.day,
      start = add(d, -((toD(d).getUTCDay() + 6) % 7)),
      on = ev.filter((e) => day(e.v) === d);
    const strip = Array.from({ length: 7 }, (_, i) => {
      let a = add(start, i);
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
    const next = ev.find((e) => day(e.v) > d),
      previous = ev.filter((e) => day(e.v) < d).at(-1);
    const toEvent = next || previous;
    const rows = on
      .map((e) =>
        btn(
          e.r ? "result" : "task",
          '<span class="when">' +
            when(e.v).split(" ")[0] +
            "<small>" +
            when(e.v).split(" ")[1] +
            "</small></span>" +
            pair(
              e.r?.[1] || e.t.n,
              e.t.p +
                " · " +
                (e.code === "Next"
                  ? "Next target"
                  : e.code === "Run"
                    ? "Recorded"
                    : e.code),
            ) +
            chevron,
          "row",
          e.r ? e.t.i + "," + e.j : e.t.i,
        ),
      )
      .join("");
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
      section(
        dayName(d) + ", " + dateLabel(d),
        btn("day", "Today", "", today),
      ) +
      (rows
        ? box(rows)
        : no(
            "No entries on this date",
            toEvent
              ? btn(
                  "day",
                  "Jump to " + dateLabel(toEvent.v),
                  "",
                  day(toEvent.v),
                )
              : filters().length || s.q
                ? btn("reset", "Clear filters")
                : btn("choose", "Switch project"),
          )) +
      '<p class="quiet">Phoenix time · Dec 19, 2026 snapshot. Dots mark dates with entries. Estimates cover part of December.</p>'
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
      data.filter((t) => t.r.length).length +
      " tasks. Conversation follow-ups have no separate log here.</div>"
    );
  }
  function detail() {
    const t = data[s.detail],
      r = t.r[s.run],
      fact = (k, v) =>
        '<span class="stack"><small>' +
        k +
        "</small><b>" +
        esc(v) +
        "</b></span>";
    return (
      (r
        ? section(stamp(r[0]) + " · " + r[2]) +
          box(
            '<div class="row"><span class="stack"><b>' +
              esc(r[1] || "Untitled result") +
              "</b><small>" +
              esc(r[4] || "No inbox summary recorded") +
              "</small></span></div>",
          )
        : "") +
      '<h3 class="detailtitle">' +
      esc(t.n) +
      '</h3><p class="quiet">' +
      esc(t.p + " · " + t.c.join(" · ")) +
      '</p><div class="box facts">' +
      fact("Status", t.s) +
      fact("Mode", t.k) +
      fact("Schedule", t.l) +
      fact("Last run", stamp(t.a)) +
      fact("Next target", stamp(t.u)) +
      fact("Planned start", stamp(t.b)) +
      "</div>" +
      (t.note ? '<p class="copy">' + esc(t.note) + "</p>" : "") +
      section("Run history · " + t.r.length) +
      (t.r.length
        ? box(t.r.map((r, j) => runrow({ t, r, j, v: r[0] })).join(""))
        : '<p class="quiet">' +
          (t.k === "Follow-up"
            ? "This follow-up has no separate run log."
            : "No linked runs in this snapshot.") +
          "</p>")
    );
  }
  function drawBody() {
    const list = filtered();
    body.innerHTML =
      s.tab === 0 && !s.p
        ? directory()
        : [summary, tasks, agenda, results][s.tab](list);
    icons();
  }
  function render(pos = 0) {
    const dir = !s.tab && !s.p,
      inside = !!data[s.detail],
      scoped = !!s.p || !!s.tab;
    let top = inside
      ? btn(
          "back",
          ico("chevron-left") +
            (timeline.length > 1
              ? "Back"
              : s.tab === 0 && s.p
                ? s.p
                : tabs[s.tab]),
          "scope",
          "",
          label(
            "Back to " +
              (timeline.length > 1
                ? "previous detail"
                : s.tab === 0 && s.p
                  ? s.p
                  : tabs[s.tab]),
          ),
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
    head.innerHTML = inside
      ? '<div class="bar">' +
        top +
        "<small>" +
        (s.run >= 0 ? "Run details" : "Task details") +
        "</small></div>"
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
          ? findbar("Find a project", mainSearch)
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
    nav.innerHTML = tabs
      .map((t, i) =>
        btn(
          "tab",
          ico(tabico[i]) + t,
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
  function updateCount() {
    const list = filtered(draft);
    let n =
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
  function openSheet(mode) {
    sheet.style.transform = "";
    dialog = mode;
    pane.inert = true;
    shade.hidden = false;
    const isF = mode === "filters",
      isP = mode === "choose";
    const title = isF ? "Filters" : isP ? "Choose project" : "Jump to month";
    let markup = "";
    if (isF) {
      const groupBtns = (key, items) =>
        '<div class="choices">' +
        items
          .map((x) =>
            btn(key, esc(x), "chip", x, pressed(draft[key].includes(x))),
          )
          .join("") +
        "</div>";
      markup =
        section("Workflow type") +
        groupBtns("f", types) +
        section("Frequency") +
        groupBtns("freq", cadences) +
        '<p class="quiet">Match any selected type and any selected frequency. These filters follow you across views.</p>';
    } else if (isP) markup = projectPicker();
    else {
      const es = events.filter((e) => isMatch(e.t)),
        ms = unique(es.map((e) => e.v.slice(0, 7)));
      markup = ms.length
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
    if (!dialog) return;
    const close = () => {
      dialog = "";
      shade.hidden = true;
      pane.inert = false;
      sheet.innerHTML = "";
      sheet.style.transform = "";
      lastFocus?.focus({ preventScroll: true });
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
  function clearFilters() {
    s.f = [];
    s.freq = [];
    s.q = "";
    resetPositions();
  }
  const reduced = () =>
    window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  function move(node, from = "none", duration = 165) {
    if (!node || !node.animate || reduced()) return;
    node.animate(
      [
        { transform: from, opacity: from === "none" ? 0.45 : 0.7 },
        { transform: "none", opacity: 1 },
      ],
      { duration, easing: "cubic-bezier(.2,.78,.22,1)" },
    );
  }
  let timeline = [],
    details = [[], [], [], []],
    announceTimer;
  function resetPositions() {
    positions.fill(0);
    details = [[], [], [], []];
    timeline = [];
  }
  function announce() {
    clearTimeout(announceTimer);
    const dir = !s.tab && !s.p,
      heading =
        data[s.detail]?.n ||
        (dir ? "Projects" : (s.p || "All projects") + ", " + tabs[s.tab]);
    const message = dir
      ? body.querySelectorAll("[data-do=project]").length + " projects"
      : body.querySelector(".hero small,.section span,.empty b")?.innerText ||
        "";
    announceTimer = setTimeout(() => {
      pick(".spoken").textContent = heading + (message ? ", " + message : "");
    }, 170);
  }
  function focusOn(action, val, container = app) {
    const candidates = [...container.querySelectorAll("button[data-do]")];
    const target =
      candidates.find(
        (b) =>
          b.dataset.do === action &&
          (val === undefined || b.dataset.val === String(val)),
      ) || head.querySelector("button,input");
    target?.focus({ preventScroll: true });
  }
  function showDirectory() {
    const old = s.p;
    s = seed();
    resetPositions();
    render(returnPos);
    move(body, "translateX(-22px)");
    if (
      old &&
      [...body.querySelectorAll("[data-do=project]")].some(
        (b) => b.dataset.val === old,
      )
    )
      focusOn("project", old);
    else head.querySelector("input")?.focus({ preventScroll: true });
    announce();
  }
  function changeTab(i) {
    if (s.tab === 0 && !s.p) returnPos = body.scrollTop;
    details[s.tab] = timeline;
    if (!timeline.length) positions[s.tab] = body.scrollTop;
    else timeline.at(-1).scroll = body.scrollTop;
    const same = i === s.tab;
    if (same && i === 0 && s.p && !timeline.length) {
      showDirectory();
      return;
    }
    if (same) details[i] = [];
    timeline = details[i];
    const route = timeline.at(-1);
    s.detail = route?.id ?? -1;
    s.run = route?.run ?? -1;
    s.tab = i;
    if (same) positions[i] = 0;
    render(route?.scroll ?? positions[i]);
    focusOn("tab", i, nav);
    move(body);
    announce();
  }
  host.addEventListener("input", (e) => {
    if (e.target.tagName !== "INPUT") return;
    if (dialog === "choose") {
      pick(".sheetBody").innerHTML = projectPicker(e.target.value);
      icons();
      pick(".sheetCount").textContent =
        pick(".sheetBody").querySelectorAll("button").length + " choices";
      return;
    }
    if (s.tab === 0) mainSearch = e.target.value;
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
      lastFocus = el;
      draft = { ...s, f: [...s.f], freq: [...s.freq] };
      openSheet(k);
      return;
    }
    if (k === "close") {
      dismiss(true);
      return;
    }
    if (k === "clear") {
      draft.f = [];
      draft.freq = [];
      sheet
        .querySelectorAll(".chip")
        .forEach((b) => b.setAttribute("aria-pressed", "false"));
      updateCount();
      return;
    }
    if (k === "f" || k === "freq") {
      const arr = draft[k];
      if (arr.includes(v)) arr.splice(arr.indexOf(v), 1);
      else arr.push(v);
      el.setAttribute("aria-pressed", String(arr.includes(v)));
      updateCount();
      return;
    }
    if (k === "apply") {
      s.f = draft.f;
      s.freq = draft.freq;
      resetPositions();
    }
    if (dialog) dismiss();
    if (k === "tab") {
      changeTab(+v);
      return;
    }
    if (k === "directory") {
      showDirectory();
      return;
    }
    if (
      k === "project" ||
      k === "selectProject" ||
      k === "allTasks" ||
      k === "allresults"
    ) {
      if (s.tab === 0 && !s.p) returnPos = body.scrollTop;
      s.p = v;
      if (k === "selectProject") {
        resetPositions();
        mainSearch = "";
        returnPos = 0;
      } else {
        clearFilters();
        s.st = "Active";
        s.day = today;
      }
      if (k === "allTasks") {
        s.tab = 1;
        s.st = "All";
      }
      if (k === "allresults") s.tab = 3;
    }
    if (k === "reset") clearFilters();
    if (k === "noquery") {
      s.q = "";
      resetPositions();
    }
    if (k === "remove") {
      s.f = s.f.filter((t) => t !== v);
      s.freq = s.freq.filter((t) => t !== v);
      resetPositions();
    }
    if (k === "status" || k === "library") {
      if (k === "library") positions[s.tab] = body.scrollTop;
      s.st = v;
      s.tab = 1;
      timeline = details[1] = [];
    }
    if (k === "day") s.day = v;
    if (k === "week") s.day = add(s.day, +v);
    if (k === "task" || k === "result") {
      if (!timeline.length) positions[s.tab] = body.scrollTop;
      else timeline.at(-1).scroll = body.scrollTop;
      const [id, idx] = v.split(",").map(Number);
      s.detail = id;
      s.run = idx ?? -1;
      if (timeline.at(-1)?.id !== id || timeline.at(-1)?.run !== s.run)
        timeline.push({ id, run: s.run, action: k, val: v, scroll: 0 });
    }
    let prev;
    if (k === "back") {
      prev = timeline.pop();
      s.detail = timeline.at(-1)?.id ?? -1;
      s.run = timeline.at(-1)?.run ?? -1;
    }
    render(k === "back" ? (timeline.at(-1)?.scroll ?? positions[s.tab]) : 0);
    if (k === "back") {
      if (prev) focusOn(prev.action, prev.val, body);
      move(body, "translateX(-22px)");
    } else if (k === "task" || k === "result") {
      focusOn("back");
      move(body, "translateX(22px)");
    } else if (k === "project") {
      focusOn("directory");
      move(body, "translateX(22px)");
    } else if (k === "week") {
      focusOn(k, v);
      move(pick(".week"), "translateX(" + (+v > 0 ? 32 : -32) + "px)");
    } else if (k === "day") {
      focusOn(k, v);
      move(body.querySelector(".box,.empty"));
    } else if (k === "status" || k === "library") focusOn("status", v);
    else if (k === "selectProject" || k === "allTasks" || k === "allresults")
      focusOn("choose");
    else focusOn("filters");
    announce();
  });
  host.addEventListener("keydown", (e) => {
    if (e.key === "Enter" && e.target.matches('input[type="search"]')) {
      e.preventDefault();
      e.target.blur();
      return;
    }
    if (!dialog && e.key === "Escape" && s.detail >= 0) {
      e.preventDefault();
      pick("[data-do=back]").click();
      return;
    }
    if (!dialog) return;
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
  render();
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
})();
