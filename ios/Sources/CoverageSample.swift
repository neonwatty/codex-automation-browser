#if DEBUG && targetEnvironment(simulator)
  import Foundation

  enum CoverageTopic: String, CaseIterable {
    case issues = "Issue Triage"
    case code = "Code Health"
    case dependencies = "Dependabot"
    case growth = "Growth & Analytics"
    case production = "Production Health"
    case exports = "First exports"

    var timing: String {
      switch self {
      case .issues: "Daily · 09:00"
      case .code: "Mon · 09:00"
      case .dependencies: "Tue · 10:00"
      case .growth: "Monthly on the 1st at 08:00"
      case .production: "Every 6 hours"
      case .exports: "Fri · 09:00"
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
        "Compare first exports and visitor counts with the previous month. Call out changes worth investigating."
      case .production:
        "Check Sentry for regressions and affected users. If access is missing, request setup on the Mac."
      case .exports:
        "Compare visits and first exports with last week. Leave the monthly review unchanged."
      }
    }
  }

  struct CoverageSample: Hashable, Identifiable {
    enum Status: String, CaseIterable {
      case suggested = "Suggested by Codex"
      case gap = "Gap"
      case scheduled = "Scheduled"
      case excluded = "Excluded"
      case unknown = "Unknown"
    }

    static let projects = ["Juniper", "Meadow", "Orchard", "River"]
    static let core: [CoverageTopic] = [.issues, .code, .dependencies, .growth]
    static let all = projects.flatMap { project in
      CoverageTopic.allCases.compactMap { topic in
        topic == .exports && project != "Meadow"
          ? nil : CoverageSample(project: project, topic: topic)
      }
    }

    static let schedules = Set(RunSamples.reports.map(\.schedule)).sorted { $0.key < $1.key }

    static func currentSchedule(_ key: String) -> SampleSchedule? {
      guard ProcessInfo.processInfo.arguments.contains(RunSamples.argument) else { return nil }
      return schedules.first { $0.key == key }
    }

    static func suggestion(for run: RunReport) -> Self? {
      all.first { $0.source?.id == run.id && $0.status == .suggested }
    }

    let project: String
    let topic: CoverageTopic
    var id: String { project + " — " + topic.rawValue }

    var schedule: SampleSchedule? { Self.schedules.first { $0.key == id } }

    var references: [SampleSchedule] {
      Self.schedules.filter {
        $0.workflow == topic.rawValue && $0.project != project && $0.samplePrompt != nil
      }
    }

    var source: RunReport? {
      guard topic == .exports else { return nil }
      return RunSamples.reports.first { $0.schedule.project == project && $0.id == "visits" }
    }

    // The sample declares scope explicitly. An absent schedule alone is never a gap.
    var status: Status {
      if schedule != nil { return .scheduled }
      if source?.audit.suggestion != nil { return .suggested }
      switch (project, topic) {
      case ("Orchard", .dependencies), ("Orchard", .production), ("River", .code),
        ("Juniper", .issues):
        return .gap
      case ("River", .growth), ("Juniper", .growth):
        return .excluded
      default: return .unknown
      }
    }

    var reason: String {
      switch status {
      case .suggested: return source?.audit.suggestion ?? ""
      case .scheduled: return schedule?.cadence ?? ""
      case .excluded: return "This internal project doesn’t collect product analytics."
      case .unknown: return "It’s unclear whether this workflow applies to \(project)."
      case .gap:
        switch topic {
        case .dependencies: return "Dependabot opens updates here, but no schedule reviews them."
        case .code: return "River has a weekly maintenance window with no code health review."
        case .production: return "Orchard uses Sentry. No automation checks for new errors."
        default: return "Juniper accepts issues, but no schedule checks for new reports."
        }
      }
    }

    var canDraft: Bool { status == .gap || status == .suggested }
  }

  struct SampleRequest: Hashable {
    let target: CoverageSample
    let reference: SampleSchedule?
    let note: String

    var cadence: String { reference?.cadence ?? target.topic.timing }

    var prompt: String {
      let basis = reference.map { " Follow the review structure used for \($0.project)." } ?? ""
      return """
        For \(target.project), use this checklist. \(target.topic.instructions)\(basis)

        Report only. Summarize results, evidence and decisions. Do not edit, post comments, merge or deploy.
        """
    }
  }

  extension SampleSchedule {
    var sampleAuthority: String {
      switch workflow {
      case "Dependabot": "Conditional merge"
      case "Issue Triage": "Local fixes"
      case "Production Health": "Unknown"
      default: "Report only"
      }
    }

    var samplePrompt: String? {
      guard let topic = CoverageTopic(rawValue: workflow), sampleAuthority != "Unknown" else {
        return nil
      }
      let limit: String
      switch topic {
      case .dependencies: limit = "Merge only compatible updates after required checks pass."
      case .issues: limit = "Fix locally and test. Do not push changes."
      default: limit = "Report findings only."
      }
      return
        "Work in \(project). \(topic.instructions) \(limit) Summarize the outcome and evidence."
    }
  }
#endif
