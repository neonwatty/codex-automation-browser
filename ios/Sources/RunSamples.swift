#if DEBUG && targetEnvironment(simulator)
  import BonsaiKit
  import Foundation

  struct SampleSchedule: Hashable {
    let project: String
    let workflow: String
    let cadence: String
    let next: String

    var key: String { project + " — " + workflow }
  }

  enum RunSamples {
    static let argument = "--runs-fixture"
    static let referenceDate = ISO8601DateFormatter().date(
      from: RunReport.Day.today.date + "T18:00:00Z")

    private static let updates = SampleSchedule(
      project: "River", workflow: "Dependabot", cadence: "Tue · 10:00", next: "2026-12-29 10:00")
    private static let triage = SampleSchedule(
      project: "Orchard", workflow: "Issue Triage", cadence: "Daily · 09:00",
      next: "2026-12-23 09:00")
    private static let intake = SampleSchedule(
      project: "River", workflow: "Issue Triage", cadence: "Daily · 09:30", next: "2026-12-23 09:30"
    )
    private static let preview = SampleSchedule(
      project: "Juniper", workflow: "Production Health", cadence: "Every 4 hours",
      next: "2026-12-22 14:00")
    private static let health = SampleSchedule(
      project: "Orchard", workflow: "Code Health", cadence: "Mon · 08:00", next: "2026-12-28 08:00")
    private static let analytics = SampleSchedule(
      project: "Meadow", workflow: "Growth & Analytics", cadence: "Monthly on the 22nd",
      next: "2027-01-22 08:00")
    private static let dependencies = SampleSchedule(
      project: "Juniper", workflow: "Dependabot", cadence: "Tue · 07:00", next: "2026-12-29 07:00")

    static let reports: [RunReport] = [
      .init(
        id: "driver", schedule: updates, day: .today, clock: "10:03",
        placement: .attention(.decision),
        summary: "Four updates merged. The database driver upgrade needs a decision.", unread: true),
      .init(
        id: "upload", schedule: triage, day: .today, clock: "09:01",
        placement: .attention(.review),
        summary: "A fix for failed uploads is ready for local review.", unread: true, flagged: true),
      .init(
        id: "lint", schedule: dependencies, day: .today, clock: "07:03",
        placement: .report,
        summary: "Two updates merged. The next check will revisit lint compatibility."),
      .init(
        id: "visits", schedule: analytics, day: .today, clock: "08:02",
        placement: .report, summary: "More visitors finished their first export this month."),
      .init(
        id: "clean", schedule: intake, day: .today, clock: "09:31",
        placement: .digest, summary: "No new issues or outstanding fixes."),
      .init(
        id: "delivery", schedule: preview, day: .today, clock: "10:01",
        placement: .digest, summary: "The test submission arrived and was removed."),
      .init(
        id: "startup", schedule: preview, day: .today, clock: "06:01",
        placement: .digest, summary: "Production checks passed."),
      .init(
        id: "cleanup", schedule: health, day: .yesterday, clock: "08:03",
        placement: .report, summary: "Five cleanup candidates found in the editor."),
      .init(
        id: "empty", schedule: intake, day: .yesterday, clock: "09:30",
        placement: .digest, summary: "No reports needed follow-up."),
      .init(
        id: "unknown", schedule: triage, day: .yesterday, clock: "09:02",
        placement: .unavailable, summary: "Only the scheduled run title was saved."),
      .init(
        id: "timeout", schedule: preview, day: .sunday, clock: "14:04",
        placement: .attention(.investigate),
        summary: "Preview timed out twice. Check the delivery receipt.",
        archived: true),
      .init(
        id: "access", schedule: preview, day: .sunday, clock: "10:01",
        placement: .attention(.interrupted), summary: "Access expired before the check finished.",
        archived: true),
      .init(
        id: "routine", schedule: intake, day: .sunday, clock: "09:31",
        placement: .digest, summary: "No open issues required action."),
    ]

    static var inventory: Inventory {
      let schedules = Dictionary(grouping: reports, by: \.schedule)
      let tasks = schedules.keys.sorted { $0.key < $1.key }.map { schedule in
        let history = (schedules[schedule] ?? []).sorted { $0.timestamp > $1.timestamp }
        return Automation(
          key: schedule.key, name: schedule.key, project: schedule.project,
          workflows: [schedule.workflow], nextRun: schedule.next, schedule: schedule.cadence,
          status: "Scheduled",
          runs: history.map {
            .init(key: $0.id, time: $0.timestamp, title: $0.summary, status: "Recorded")
          }, mode: "Standalone", lastRun: history.first?.timestamp)
      }
      return Inventory(
        tasks: tasks, label: "Sample inventory · Dec 22, 2026", zone: "America/Phoenix")
    }
  }
#endif
