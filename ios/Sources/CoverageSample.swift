#if DEBUG && targetEnvironment(simulator)
  import Foundation
  extension CoverageItem {
    static let projects = ["Juniper", "Meadow", "Orchard", "River"]
    static let all = projects.flatMap { project in
      CoverageTopic.allCases.compactMap { topic in
        topic == .suggestion || (topic == .exports && project != "Meadow")
          ? nil : CoverageItem(project: project, topic: topic)
      }
    }

    static let schedules = Set(RunSamples.reports.map(\.schedule)).sorted { $0.key < $1.key }

    static func suggestion(for run: RunReport) -> Self? {
      all.first { $0.source?.id == run.id && $0.status == .suggested }
    }

    init(project: String, topic: CoverageTopic) {
      let key = project + " — " + topic.rawValue
      let schedule = Self.schedules.first { $0.key == key }

      let references = Self.schedules.filter {
        $0.workflow == topic.rawValue && $0.project != project && $0.samplePrompt != nil
      }
      let source: RunReport? = {
        guard topic == .exports else { return nil }
        return RunSamples.reports.first { $0.schedule.project == project && $0.id == "visits" }
      }()

      // The sample declares scope explicitly. An absent schedule alone is never a gap.
      let status: Status = {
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
      }()
      let reason = Self.reason(status, topic, project, schedule, source)
      self.init(
        project: project, topic: topic, status: status, reason: reason,
        matches: [schedule].compactMap { $0 }, references: references, source: source)
    }
    private static func reason(
      _ status: Status, _ topic: CoverageTopic, _ project: String, _ schedule: RunSchedule?,
      _ source: RunReport?
    ) -> String {
      switch status {
      case .suggested: return source?.audit.suggestion ?? ""
      case .scheduled: return schedule?.cadence ?? ""
      case .inactive: return "Inactive"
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
  }
  extension RunSchedule {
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
