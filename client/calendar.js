import { snapshot } from "./dom.js";
const when = (v) =>
  v
    ? (+v.slice(11, 13) % 12 || 12) +
      v.slice(13, 16) +
      (+v.slice(11, 13) > 11 ? " pm" : " am")
    : "—";
let today = snapshot.today;
export function updateDay(value) {
  today = value;
}
const day = (v) => v.slice(0, 10),
  toD = (v) => new Date(day(v) + "T12:00:00Z"),
  iso = (d) => d.toISOString().slice(0, 10),
  add = (v, n) => iso(new Date(+toD(v) + 86400000 * n));
const dateLabel = (v) =>
  v
    ? toD(v).toLocaleDateString("en-US", {
        month: "short",
        day: "numeric",
        year: v.slice(0, 4) === today.slice(0, 4) ? undefined : "numeric",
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
const relative = (v) =>
  day(v) === today
    ? "Today"
    : day(v) === add(today, 1)
      ? "Tomorrow"
      : day(v) === add(today, -1)
        ? "Yesterday"
        : dateLabel(v);
const briefStamp = (v) => relative(v) + " · " + when(v);
export { add, dayName, day, dateLabel, when, toD, today, stamp, briefStamp };
