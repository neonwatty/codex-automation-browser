import Foundation

public enum ScheduleState: String, CaseIterable, Sendable {
  case scheduled = "Scheduled"
  case missing = "No next run"
  case paused = "Paused"
}

extension Automation {
  public var scheduleState: ScheduleState {
    if status == "Paused" { return .paused }
    return nextRun.isEmpty ? .missing : .scheduled
  }

  /// Refine name-derived labels for browsing, preserving the origin's wire format and custom tags.
  public var browsingTypes: [String] {
    let tags = workflows.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    if workflowSource == "Task name" {
      let families: [(label: String, phrase: String)] = [
        ("Issue Triage", "issue triage"),
        ("Code Health", "code health"),
        ("Growth & Analytics", "growth & analytics"),
        ("Production Health", "deployed-state adversarial audit"),
        ("Product Analytics", "compressor usage review"),
        ("Recruiter Outreach", "recruiter outreach"),
        ("Job Search", "job apply search"),
        ("Storage", "machine storage summary"),
      ]
      let title = browsingName
      let matches = families.filter { title.localizedStandardContains($0.phrase) }
      var labels = matches.map(\.label)
      if mode == "Follow-up" { labels.append("Follow-ups") }
      if !labels.isEmpty {
        let aliases = [
          "Issue Triage": "Issues", "Growth & Analytics": "Analytics",
          "Production Health": "Audits",
        ]
        let replaced = Set(labels.compactMap { aliases[$0] } + ["Other"])
        return labels + tags.filter { !replaced.contains($0) && !labels.contains($0) }
      }
    }
    return tags.isEmpty ? ["Other"] : tags
  }

  public var browsingName: String {
    let prefix = project + " — "
    return name.hasPrefix(prefix) && name.count > prefix.count
      ? String(name.dropFirst(prefix.count)) : name
  }
}

extension Inventory {
  public func groups(
    byType: Bool, query: String = "", state: ScheduleState? = nil
  ) -> [String: [Automation]] {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    var groups = [String: [Automation]]()
    for task in tasks where state == nil || task.scheduleState == state {
      let types = task.browsingTypes
      let names = byType ? types : [task.project]
      let alternatives = byType ? [task.project] : types
      let match =
        term.isEmpty || task.name.localizedStandardContains(term)
        || alternatives.contains { $0.localizedStandardContains(term) }
      for name in Set(names) where match || name.localizedStandardContains(term) {
        groups[name, default: []].append(task)
      }
    }
    return groups.mapValues { tasks in
      tasks.sorted { lhs, rhs in
        let leftScheduled = lhs.scheduleState == .scheduled
        let rightScheduled = rhs.scheduleState == .scheduled
        if leftScheduled != rightScheduled { return leftScheduled }
        if leftScheduled && lhs.nextRun != rhs.nextRun { return lhs.nextRun < rhs.nextRun }
        return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
      }
    }
  }
}
