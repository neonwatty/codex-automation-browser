#if DEBUG && targetEnvironment(simulator)
  import BonsaiKit
  import Foundation

  extension RunReport.Day {
    static let today = Self(date: "2026-12-22", rawValue: "Today")
    static let yesterday = Self(date: "2026-12-21", rawValue: "Yesterday")
    static let sunday = Self(date: "2026-12-20", rawValue: "Sun, Dec 20")
  }

  enum RunSamples {
    static let argument = "--runs-fixture"
    static let referenceDate = ISO8601DateFormatter().date(
      from: RunReport.Day.today.date + "T18:00:00Z")

    private static let updates = RunSchedule(
      project: "River", workflow: "Dependabot", cadence: "Tue · 10:00", next: "2026-12-29 10:00")
    private static let triage = RunSchedule(
      project: "Orchard", workflow: "Issue Triage", cadence: "Daily · 09:00",
      next: "2026-12-23 09:00")
    private static let intake = RunSchedule(
      project: "River", workflow: "Issue Triage", cadence: "Daily · 09:30", next: "2026-12-23 09:30"
    )
    private static let preview = RunSchedule(
      project: "Juniper", workflow: "Production Health", cadence: "Every 4 hours",
      next: "2026-12-22 14:00")
    private static let health = RunSchedule(
      project: "Orchard", workflow: "Code Health", cadence: "Mon · 08:00", next: "2026-12-28 08:00")
    private static let analytics = RunSchedule(
      project: "Meadow", workflow: "Growth & Analytics", cadence: "Monthly on the 22nd",
      next: "2027-01-22 08:00")
    private static let dependencies = RunSchedule(
      project: "Juniper", workflow: "Dependabot", cadence: "Tue · 07:00", next: "2026-12-29 07:00")

    static let reports: [RunReport] = [
      .init(
        id: "driver", schedule: updates, day: .today, clock: "10:03",
        placement: .attention(.decision),
        summary: "Four updates merged. The database driver upgrade needs a decision.",
        audit: .init(
          execution: "Partial",
          action:
            "Kept the current driver in place. The major upgrade changes how connections are shared.",
          evidence: "Four builds passed. One upgrade is on hold.",
          next: "Decide whether to migrate the connection pool."), unread: true),
      .init(
        id: "upload", schedule: triage, day: .today, clock: "09:01",
        placement: .attention(.review),
        summary: "A fix for failed uploads is ready for local review.",
        audit: .init(
          execution: "Completed",
          action: "Reproduced the failed retry and fixed it in a local worktree.",
          evidence: "18 tests passed. No code was pushed.",
          next: "Review the retry change before opening a pull request."), unread: true,
        flagged: true),
      .init(
        id: "lint", schedule: dependencies, day: .today, clock: "07:03",
        placement: .report,
        summary: "Two updates merged. The next check will revisit lint compatibility.",
        audit: .init(
          execution: "Completed",
          action: "Merged both compatible updates. Left the compiler upgrade on hold.",
          evidence: "The linter requires an earlier compiler version.",
          next: "Dependabot will check again next Tuesday.")),
      .init(
        id: "visits", schedule: analytics, day: .today, clock: "08:02",
        placement: .report, summary: "More visitors finished their first export this month.",
        audit: .init(
          execution: "Completed",
          action: "Compared first exports with the previous month. No tracking settings changed.",
          evidence: "First exports rose from 36 to 49 across 200 visits in each period.",
          suggestion: "Track first export completion weekly.")),
      .init(
        id: "clean", schedule: intake, day: .today, clock: "09:31",
        placement: .digest, summary: "No new issues or outstanding fixes.",
        audit: .init(
          execution: "Completed",
          action: "Checked new activity and reviewed outstanding fixes.",
          evidence: "No open issues changed in the last 24 hours.")),
      .init(
        id: "delivery", schedule: preview, day: .today, clock: "10:01",
        placement: .digest, summary: "The test submission arrived and was removed.",
        audit: .init(
          execution: "Completed",
          action: "Verified delivery and removed the test record.",
          evidence: "One receipt matched. No test records remain.")),
      .init(
        id: "startup", schedule: preview, day: .today, clock: "06:01",
        placement: .digest, summary: "Production checks passed.",
        audit: .init(
          execution: "Completed",
          action: "Checked the deployed version and opened the preview.",
          evidence: "The expected build loaded in 1.2 seconds.")),
      .init(
        id: "cleanup", schedule: health, day: .yesterday, clock: "08:03",
        placement: .report, summary: "Five cleanup candidates found in the editor.",
        audit: .init(
          execution: "Completed",
          action: "Traced references in the editor without editing any files.",
          evidence: "Five helpers have no callers in the current build.",
          next: "The next audit will check for runtime references.")),
      .init(
        id: "empty", schedule: intake, day: .yesterday, clock: "09:30",
        placement: .digest, summary: "No reports needed follow-up.",
        audit: .init(
          execution: "Completed",
          action: "Checked open issues and pending pull requests.",
          evidence: "No new reports or outstanding fixes.")),
      .init(
        id: "unknown", schedule: triage, day: .yesterday, clock: "09:02",
        placement: .unavailable, summary: "Only the scheduled run title was saved.",
        audit: .init(
          execution: "Unknown",
          action: "No action was recorded.",
          evidence: "The original response is unavailable. Completion could not be confirmed.")),
      .init(
        id: "timeout", schedule: preview, day: .sunday, clock: "14:04",
        placement: .attention(.investigate),
        summary: "Preview timed out twice. Check the delivery receipt.",
        audit: .init(
          execution: "Partial",
          action: "Stopped after two timeouts. No further submissions were sent.",
          evidence: "Neither attempt returned a receipt within 30 seconds.",
          next: "Look for a matching receipt before retrying."),
        archived: true),
      .init(
        id: "access", schedule: preview, day: .sunday, clock: "10:01",
        placement: .attention(.interrupted), summary: "Access expired before the check finished.",
        audit: .init(
          execution: "Interrupted",
          action: "Stopped before submitting a test record.",
          evidence: "The sign-in session expired. Delivery was not checked.",
          next: "Sign in on the Mac before the next check."),
        archived: true),
      .init(
        id: "routine", schedule: intake, day: .sunday, clock: "09:31",
        placement: .digest, summary: "No open issues required action.",
        audit: .init(
          execution: "Completed",
          action: "Reviewed the issue queue and recent changes.",
          evidence: "No unresolved items or new activity.")),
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
