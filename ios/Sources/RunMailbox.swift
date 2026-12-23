#if DEBUG && targetEnvironment(simulator)
  import Foundation

  struct RunAudit {
    let execution: String
    let action: String
    let evidence: String
    var next: String?
    var suggestion: String?
  }

  struct RunReport: Identifiable {
    enum Day: String, CaseIterable {
      case today = "Today"
      case yesterday = "Yesterday"
      case sunday = "Sun, Dec 20"

      var date: String {
        switch self {
        case .today: "2026-12-22"
        case .yesterday: "2026-12-21"
        case .sunday: "2026-12-20"
        }
      }
    }

    enum Reason: String {
      case decision = "Decision"
      case review = "Review"
      case investigate = "Investigate"
      case interrupted = "Interrupted"
    }

    enum Placement: Equatable {
      case attention(Reason)
      case report
      case unavailable
      case digest
    }

    let id: String
    let schedule: SampleSchedule
    let day: Day
    let clock: String
    let placement: Placement
    let summary: String
    let audit: RunAudit
    var unread = false
    var flagged = false
    var archived = false

    var timestamp: String { day.date + " " + clock }

    var needsAttention: Bool {
      if case .attention = placement { return true }
      return false
    }
  }

  struct RunFilter: Equatable {
    enum Period: String, CaseIterable {
      case all = "All dates"
      case today = "Today"
      case recent = "Last 2 days"
    }

    var project: String?
    var workflow: String?
    var period = Period.all

    var label: String {
      [project, workflow, period == .all ? nil : period.rawValue]
        .compactMap { $0 }.joined(separator: " · ")
    }

    func includes(_ run: RunReport) -> Bool {
      if let project, project != run.schedule.project { return false }
      if let workflow, workflow != run.schedule.workflow { return false }
      switch period {
      case .all: return true
      case .today: return run.day == .today
      case .recent: return run.day == .today || run.day == .yesterday
      }
    }
  }

  struct RunMailbox {
    enum Folder: String, CaseIterable {
      case inbox = "Inbox"
      case flagged = "Flagged"
      case archive = "Archive"
    }

    enum Action {
      case flag
      case archive
    }

    struct Change: Identifiable {
      let id = UUID()
      let reportID: String
      let action: Action
      let message: String
      let reopen: Bool
    }

    var reports: [RunReport]
    var expandedID: String?
    var lastChange: Change?
    var folder = Folder.inbox {
      didSet { expandedID = nil }
    }
    var filter = RunFilter() {
      didSet { expandedID = nil }
    }

    mutating func toggleDetails(_ id: String) {
      guard let index = reports.firstIndex(where: { $0.id == id }) else { return }
      expandedID = expandedID == id ? nil : id
      reports[index].unread = false
    }

    mutating func perform(_ action: Action, on id: String) {
      guard let index = reports.firstIndex(where: { $0.id == id }) else { return }
      let message: String
      switch action {
      case .flag:
        reports[index].flagged.toggle()
        message = reports[index].flagged ? "Run flagged" : "Flag removed"
      case .archive:
        reports[index].archived.toggle()
        message = reports[index].archived ? "Run archived" : "Moved to inbox"
      }
      lastChange = Change(reportID: id, action: action, message: message, reopen: expandedID == id)
      if expandedID == id { expandedID = nil }
    }

    mutating func undo() {
      guard let change = lastChange else { return }
      let keepOpen = expandedID == change.reportID || change.reopen
      perform(change.action, on: change.reportID)
      if keepOpen, expandedID == nil, visible.contains(where: { $0.id == change.reportID }) {
        expandedID = change.reportID
      }
      lastChange = nil
    }

    var badge: Int {
      reports.count { $0.needsAttention && !$0.archived }
    }

    var visible: [RunReport] {
      reports.filter { run in
        guard filter.includes(run) else { return false }
        switch folder {
        case .inbox: return !run.archived
        case .flagged: return run.flagged
        case .archive: return run.archived
        }
      }.sorted { $0.timestamp > $1.timestamp }
    }

    var attention: [RunReport] {
      folder == .inbox ? visible.filter(\.needsAttention) : []
    }

    func entries(on day: RunReport.Day) -> [RunReport] {
      visible.filter { $0.day == day && (folder != .inbox || !$0.needsAttention) }
    }
  }
#endif
