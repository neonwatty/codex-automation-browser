const days = {
  MO: "Mon",
  TU: "Tue",
  WE: "Wed",
  TH: "Thu",
  FR: "Fri",
  SA: "Sat",
  SU: "Sun",
};
const intervalUnits = {
  MINUTELY: "minute",
  HOURLY: "hour",
  DAILY: "day",
  WEEKLY: "week",
  MONTHLY: "month",
  YEARLY: "year",
};

export function schedule(rule) {
  const line = rule?.split(/\r?\n/).find((x) => /^(RRULE:)?FREQ=/.test(x));
  const parts = Object.fromEntries(
    (line || "")
      .replace(/^RRULE:/, "")
      .split(";")
      .map((pair) => pair.split("=")),
  );
  if (parts.COUNT === "1")
    return { frequency: "One-time", schedule: "One-time" };
  if (parts.BYSECOND === "0") delete parts.BYSECOND;
  const custom = { frequency: "Custom", schedule: "Custom schedule" };
  if (
    Object.keys(parts).some(
      (key) =>
        !["FREQ", "INTERVAL", "BYHOUR", "BYMINUTE", "BYDAY"].includes(key),
    )
  )
    return custom;
  const unit = Object.hasOwn(intervalUnits, parts.FREQ)
    ? intervalUnits[parts.FREQ]
    : null;
  const count = Number(parts.INTERVAL ?? 1);
  if (!unit || !Number.isSafeInteger(count) || count < 1) return custom;
  if (parts.BYDAY && parts.FREQ !== "WEEKLY") return custom;
  if (count > 1 || unit === "hour" || unit === "minute") {
    if (parts.BYDAY || parts.BYHOUR || parts.BYMINUTE) return custom;
    return {
      frequency: "Interval",
      schedule:
        count === 1 ? "Every " + unit : "Every " + count + " " + unit + "s",
    };
  }
  const f = { day: "Daily", week: "Weekly", month: "Monthly", year: "Yearly" }[
    unit
  ];
  const weekdays = parts.BYDAY?.split(",") ?? [];
  if (weekdays.some((x) => !Object.hasOwn(days, x))) return custom;
  const label = weekdays.length ? weekdays.map((x) => days[x]).join(", ") : f;
  const hours = parts.BYHOUR?.split(",") ?? [];
  const minute = parts.BYMINUTE;
  if (
    (minute && !hours.length) ||
    (hours.length &&
      (!/^(?:[0-5]?\d)$/.test(minute) ||
        hours.some((x) => !/^([01]?\d|2[0-3])$/.test(x))))
  )
    return custom;
  const times = hours.map(
    (x) => x.padStart(2, "0") + ":" + minute.padStart(2, "0"),
  );
  return {
    frequency: f,
    schedule: times.length ? label + " · " + times.join(", ") : label,
  };
}

const categories = [
  ["Dependabot", /dependabot/i],
  ["Sentry", /sentry/i],
  ["Issues", /\bissues?\b/i],
  ["PR & CI", /\b(prs?|ci|pull requests?)\b/i],
  ["Monitoring", /\b(monitor|watch|check|track|monitoring|poll)\b/i],
  ["SEO", /\bseo\b/i],
  ["Analytics", /\b(analytics|posthog)\b/i],
  ["Reminders", /\b(remind|reminder)\b/i],
  ["Deploys", /\b(deploy|deployment|deployments|deploys)\b/i],
  ["Audits", /\baudit(s|ing)?\b/i],
];
export function workflows(name) {
  const tags = categories
    .filter(([, pattern]) => pattern.test(name))
    .map(([tag]) => tag);
  return tags.length ? tags : ["Other"];
}
