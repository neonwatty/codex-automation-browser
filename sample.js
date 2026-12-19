// Entirely fictional tasks for the public demo.
export const sample = {
  today: "2026-12-19",
  zone: "America/Phoenix",
  label: "Demo · Dec 19, 7:06 am MST",
  icons: {
    Orchard: ["sprout", "acc"],
    Beacon: ["radio", "purple"],
    Canvas: ["palette", "sky"],
    Relay: ["send", "gold"],
    Lake: ["waves", "sky"],
    Forge: ["hammer", "orange1"],
  },
  tasks: [
    [
      "Orchard",
      "Triage new issues",
      "Issues",
      "Daily",
      "09:00",
      "2026-12-19 09:00",
      "Group open reports by severity.",
    ],
    [
      "Orchard",
      "Review dependency updates",
      "Dependabot",
      "Interval",
      "Every 4 hours",
      "Paused",
      "Summarize package updates.",
    ],
    [
      "Orchard",
      "Check launch metrics",
      "Analytics",
      "One-time",
      "",
      "No next run",
      "Look for changes after the release.",
    ],
    [
      "Beacon",
      "Review alerts",
      "Sentry",
      "Daily",
      "10:00",
      "2026-12-19 10:00",
      "Summarize new errors in the last day.",
    ],
    [
      "Beacon",
      "Check release notes",
      "Deploys",
      "Weekly",
      "Mondays · 8 am",
      "2026-12-21 08:00",
      "Collect recently shipped updates.",
    ],
    [
      "Canvas",
      "Weekly design review",
      "Audits",
      "Weekly",
      "Tuesdays · 9 am",
      "2026-12-22 09:00",
      "Review changes to shared components.",
    ],
    [
      "Canvas",
      "Check keyboard navigation",
      "Audits",
      "One-time",
      "",
      "Paused",
      "Review focus after opening dialogs.",
    ],
    [
      "Relay",
      "Review failed checks",
      "PR & CI",
      "Weekdays",
      "Weekdays · noon",
      "2026-12-21 12:00",
      "Summarize failed checks.",
    ],
    [
      "Lake",
      "Check data freshness",
      "Monitoring",
      "Interval",
      "Every 4 hours",
      "2026-12-19 11:00",
      "Report stale inputs.",
    ],
    [
      "Forge",
      "Review dependency updates",
      "Dependabot",
      "Weekly",
      "Fridays · 2 pm",
      "Paused",
      "Report outstanding updates.",
    ],
  ].map(([p, n, type, f, time, when, note], i) => {
    const u = when.startsWith("2026") ? when : "";
    const r =
      i === 0
        ? [
            {
              time: "2026-12-18 09:01",
              title: "Two reports need review",
              status: "Completed",
              summary: "One crash and one display issue.",
            },
            {
              time: "2026-12-17 09:00",
              title: "Issue queue clear",
              status: "Completed",
              summary: "No new reports.",
            },
          ]
        : i === 3
          ? [
              {
                time: "2026-12-18 10:02",
                title: "One new error",
                status: "Completed",
                summary: "A request timed out during sync.",
              },
            ]
          : [];
    return {
      index: i,
      project: p,
      name: n,
      workflows: [type],
      frequency: f,
      schedule: f === "Daily" ? "Daily · " + time : time || f,
      status: u ? "Scheduled" : when,
      mode: "Standalone",
      lastRun: r[0]?.time || "",
      nominalTarget: u,
      nextRun: u,
      runs: r,
      note,
      repo: p.toLowerCase(),
    };
  }),
};
