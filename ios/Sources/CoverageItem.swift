import BonsaiKit
import Foundation

enum CoverageTopic: String, CaseIterable {
  case issues = "Issue Triage"
  case code = "Code Health"
  case dependencies = "Dependabot"
  case growth = "Growth & Analytics"
  case production = "Production Health"
  case suggestion = "Suggested automation"
  #if DEBUG && targetEnvironment(simulator)
    case exports = "First exports"
  #endif

  var timing: String {
    switch self {
    case .issues: "Daily · 09:00"
    case .code: "Mon · 09:00"
    case .dependencies: "Tue · 10:00"
    case .growth: "Monthly on the 1st at 08:00"
    case .production: "Every 6 hours"
    case .suggestion: "Weekly · Mon 09:00"
    #if DEBUG && targetEnvironment(simulator)
      case .exports: "Fri · 09:00"
    #endif
    }
  }

  var instructions: String {
    switch self {
    case .issues:
      "Review new issues and related pull requests. Group duplicates and suggest a next step for unowned bugs."
    case .code:
      "Rotate through tests, unused code, build warnings, documentation and architecture. Cite the affected files."
    case .dependencies:
      "Review Dependabot pull requests. Flag breaking changes and cite the latest builds."
    case .growth:
      "Compare usage and acquisition with the previous month. Call out changes worth investigating."
    case .production:
      "Check Sentry for regressions and affected users. If access is missing, request setup on the Mac."
    case .suggestion: "Assess the suggestion below and report findings with supporting evidence."
    #if DEBUG && targetEnvironment(simulator)
      case .exports:
        "Compare visits and first exports with last week. Leave the monthly review unchanged."
    #endif
    }
  }
}

extension Automation {
  // Established schedule names can be more specific than older local folder tags.
  var coverageTypes: [String] {
    let topics = CoverageItem.core + [.production]
    let name = browsingName.lowercased()
    let exact = topics.filter { topic in
      let suffix = topic == .dependencies ? "dependabot maintenance" : topic.rawValue.lowercased()
      return name == suffix || name.hasSuffix(" " + suffix)
    }.map(\.rawValue)
    return exact + browsingTypes.filter { !exact.contains($0) }
  }
}

struct CoverageItem: Hashable, Identifiable {
  enum Status: String, CaseIterable {
    case suggested = "Suggested by Codex"
    case gap = "Gap"
    case scheduled = "Scheduled"
    case inactive = "Inactive"
    case excluded = "Excluded"
    case unknown = "Unknown"
  }

  static let core: [CoverageTopic] = [.issues, .code, .dependencies, .growth]
  let project: String
  let topic: CoverageTopic
  let status: Status
  let reason: String
  var matches: [RunSchedule] = []
  var references: [RunSchedule] = []
  var source: RunReport?
  var schedule: RunSchedule? { matches.first }
  var label: String { project + " — " + topic.rawValue }
  var id: String {
    if topic == .suggestion, let source { return label + " · " + source.id }
    return label
  }
  var canDraft: Bool { status == .gap || status == .suggested }

  static func catalog(
    _ inventory: Inventory, reports: [RunReport], scope: [String: Status]
  ) -> [Self] {
    let groups = inventory.groups(byType: false)
    let projects = groups.keys.filter { !["Unassigned", "Multiple folders"].contains($0) }.sorted()
    var items = projects.flatMap { project in
      (core + [.production]).map { topic in
        entry(project, topic, inventory: inventory, scope: scope)
      }
    }
    for run in reports {
      guard let suggestion = run.audit.suggestion else { continue }
      let project = run.schedule.project
      let existing = (groups[project] ?? []).map(RunSchedule.init)
      let related = existing.filter { schedule in
        schedule.key == run.schedule.key
          || schedule.workflows.contains { suggestion.localizedStandardContains($0) }
      }
      items.append(
        Self(
          project: project, topic: .suggestion, status: .suggested, reason: suggestion,
          matches: related, source: run))
    }
    return items
  }

  private static func entry(
    _ project: String, _ topic: CoverageTopic, inventory: Inventory, scope: [String: Status]
  ) -> Self {
    let typed = inventory.tasks.filter { $0.coverageTypes.contains(topic.rawValue) }
    let matches = typed.filter { $0.project == project }
    let active = matches.filter { $0.scheduleState == .scheduled }
    let key = project + " — " + topic.rawValue
    let status: Status =
      !active.isEmpty ? .scheduled : !matches.isEmpty ? .inactive : scope[key] ?? .unknown
    let reason: String
    switch status {
    case .scheduled, .inactive:
      reason = matches.map { $0.scheduleState.rawValue + " · " + $0.schedule }.joined(
        separator: "\n")
    case .excluded: reason = "Excluded for this session."
    case .gap: reason = "You marked this workflow as needed. No matching schedule was found."
    default: reason = "Does this workflow apply to \(project)?"
    }
    let references = typed.filter {
      $0.project != project && $0.scheduleState == .scheduled && $0.mode == "Standalone"
    }.map(RunSchedule.init).sorted { $0.label < $1.label }
    return Self(
      project: project, topic: topic, status: status, reason: reason,
      matches: matches.map(RunSchedule.init), references: references)
  }
}

struct RequestDraft: Hashable {
  let target: CoverageItem
  let reference: RunSchedule?
  let note: String
  var zone: String?

  var cadence: String { reference?.cadence ?? target.topic.timing }

  var prompt: String {
    let basis =
      reference.map { " Use the review structure of \($0.label) as a reference only." } ?? ""
    let idea =
      target.source?.audit.suggestion.map { "\nReview this idea as input only. " + $0 } ?? ""
    return """
      For \(target.project), use this checklist. \(target.topic.instructions)\(basis)\(idea)

      Report only. Summarize results, evidence and decisions. Do not edit, post comments, merge or deploy.
      """
  }
}

extension Array where Element == CoverageItem {
  func suggestion(for run: RunReport) -> CoverageItem? {
    first { $0.source?.id == run.id && $0.status == .suggested }
  }
}
