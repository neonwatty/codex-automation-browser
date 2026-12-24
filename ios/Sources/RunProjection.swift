import BonsaiKit
import Foundation

struct RunSchedule: Hashable {
  let project: String
  let workflow: String
  let cadence: String
  let next: String
  var inventoryKey: String?
  var title: String?
  var otherWorkflows = [String]()
  var workflows: [String] { [workflow] + otherWorkflows }
  var key: String { inventoryKey ?? label }
  var label: String { project + " — " + (title ?? workflow) }
}

extension RunSchedule {
  init(_ task: Automation) {
    let types = task.coverageTypes
    self.init(
      project: task.project, workflow: types.first ?? task.browsingName,
      cadence: task.schedule, next: task.nextRun, inventoryKey: task.key, title: task.browsingName,
      otherWorkflows: Array(types.dropFirst()))
  }
}

extension RunMailbox {
  mutating func refresh(_ inventory: Inventory, records: [RunRecord]) {
    let past = Dictionary(grouping: reports, by: \.id)
    let indexed = Dictionary(grouping: records, by: { $0.taskKey + "/" + $0.runKey })
    let dates = ReportDates(today: inventory.today)
    var seen = Set<String>()
    reports = inventory.tasks.flatMap { task in
      let schedule = RunSchedule(task)
      return task.runs.compactMap { run -> RunReport? in
        let identifier = task.key + "/" + run.key
        guard seen.insert(identifier).inserted else { return nil }
        let candidates = indexed[identifier] ?? []
        let record = candidates.count == 1 ? candidates.first : nil
        let previous = past[identifier]?.first
        var report = RunReport.project(
          id: identifier, schedule: schedule, run: run, day: dates.day(run.time), record: record)
        report.flagged = previous?.flagged ?? false
        report.archived = previous?.archived ?? false
        report.unread = previous?.unread ?? true
        return report
      }
    }
    if let expandedID, !seen.contains(expandedID) { self.expandedID = nil }
    if let lastChange, !seen.contains(lastChange.reportID) { self.lastChange = nil }
  }
}

private struct ReportDates {
  let today: String?
  let yesterday: String?

  init(today: String?) {
    self.today = today
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd"
    yesterday = today.flatMap { formatter.date(from: $0) }.map {
      formatter.string(from: $0.addingTimeInterval(-86400))
    }
  }

  func day(_ stamp: String) -> RunReport.Day {
    let date = String(stamp.prefix(10))
    let label = date == today ? "Today" : date == yesterday ? "Yesterday" : date
    return .init(date: date, rawValue: label.isEmpty ? "Unknown date" : label)
  }
}

extension RunReport {
  fileprivate static func project(
    id: String, schedule: RunSchedule, run: Automation.Run, day: Day, record: RunRecord?
  ) -> Self {
    let clock = String(run.time.dropFirst(11))
    guard let original = record?.original else {
      let text = record?.inboxSummary?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let title = run.title.isEmpty ? "No title recorded" : run.title
      return .init(
        id: id, schedule: schedule, day: day, clock: clock,
        placement: text.isEmpty ? .unavailable : .report,
        summary: text.isEmpty ? title : text,
        audit: .init(
          execution: "Outcome unknown", action: "No verified action available.",
          evidence: "No original report loaded. Codex status · " + run.status,
          provenance: text.isEmpty ? "Run title only" : "Unverified inbox summary"))
    }
    let placement: Placement
    switch original.placement {
    case .digest: placement = .digest
    case .report: placement = .report
    case .attention:
      placement = .attention(original.execution == "Blocked" ? .interrupted : .review)
    }
    let finding = [
      original.finding, original.confidence + " confidence",
      original.human.map { "Human action · " + $0 }, original.owner.map { "Owner · " + $0 },
    ]
    .compactMap { $0 }.joined(separator: " · ")
    return .init(
      id: id, schedule: schedule, day: day, clock: clock, placement: placement,
      summary: original.summary,
      audit: .init(
        execution: original.execution + " · " + original.outcome, action: original.action,
        evidence: original.evidence, next: original.next, suggestion: original.suggestion,
        provenance: "Original scheduled report", finding: finding))
  }
}
