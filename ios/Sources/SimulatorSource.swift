#if DEBUG && targetEnvironment(simulator)
  import BonsaiKit
  import Foundation

  @MainActor
  enum SimulatorSource {
    static var example: Inventory {
      let runs: [Automation.Run] = [
        .init(
          key: "a", time: "2026-12-21 08:30", title: "Review the upload retry policy",
          status: "Archived"),
        .init(key: "b", time: "2026-12-14 08:30", title: "Check slow tests", status: "Archived"),
      ]
      func item(
        _ key: String, _ project: String, _ name: String, _ next: String, _ schedule: String,
        paused: Bool = false, lastRun: String? = nil, history: [Automation.Run] = []
      ) -> Automation {
        Automation(
          key: key, name: project + " — " + name, project: project,
          workflows: Labels.workflows(name),
          nextRun: next, schedule: schedule,
          status: paused ? "Paused" : next.isEmpty ? "No next run" : "Scheduled",
          runs: history, workflowSource: "Task name", mode: "Standalone", lastRun: lastRun)
      }
      return Inventory(
        tasks: [
          item(
            "1", "Orchard", "Weekly Code Health", "2026-12-28 08:30", "Mon · 08:30", history: runs),
          item("2", "Orchard", "Daily Issue Triage", "2026-12-23 08:00", "Every day · 08:00"),
          item(
            "3", "Orchard", "Dependency review", "", "Weekly", paused: true,
            lastRun: "2026-12-11 10:00"),
          item("4", "River", "Daily Issue Triage", "2026-12-23 08:30", "Every day · 08:30"),
          item("5", "River", "Weekly Dependabot Maintenance", "", "Tue · 07:00"),
          item("6", "Juniper", "Monthly Growth & Analytics", "2027-01-10 08:00", "Monthly"),
          item("7", "Meadow", "Daily Issue Triage", "", "Daily", paused: true),
        ], label: "Sample inventory", zone: "America/Phoenix")
    }

    static let ownerRecords: [RunRecord] = [
      .init(
        taskKey: "1", runKey: "a",
        original: RunOutcome(
          """
          Execution — Completed
          Outcome — Needs attention
          Finding — Open
          Summary — A review of the upload retry policy is ready.
          Evidence — Two timeouts during the test run.
          Recommended action — Review retry limits.
          Confidence — High
          Action taken — Reproduced the timeout in an isolated test.
          Suggested automation — Check queue latency each week.
          Human action required — Yes
          Action owner — User
          """), inboxSummary: nil),
      .init(taskKey: "1", runKey: "b", original: nil, inboxSummary: "Earlier report"),
    ]

    // Drive the same decoding, refresh and sign-out paths as an authenticated session.
    static func recovery() -> @MainActor (URLRequest) async throws -> Data {
      var read = 0
      return { request in
        guard request.httpMethod == "GET" else { throw Transport.Failure.configuration }
        switch request.url?.path {
        case "/data":
          read += 1
          if read == 3 { throw Transport.Failure.unavailable }
          return try JSONEncoder().encode(
            Inventory(
              tasks: Self.example.tasks, label: "Owner read \(read)", zone: "America/Phoenix",
              today: "2026-12-21", live: true))
        case "/audit":
          if read == 2 { throw Transport.Failure.unavailable }
          if read >= 5 { throw Transport.Failure.access }
          return try JSONEncoder().encode(Self.ownerRecords)
        default:
          throw Transport.Failure.configuration
        }
      }
    }

    static func reader(arguments: [String]) -> (() async throws -> Inventory)? {
      if arguments.contains("--owner-fixture") {
        return {
          Inventory(
            tasks: Self.example.tasks, label: "Owner fixture", zone: "America/Phoenix",
            today: "2026-12-21", live: true)
        }
      }
      if arguments.contains(RunSamples.argument) {
        return { RunSamples.inventory }
      }
      if arguments.contains("--browse-fixture") {
        return { Self.example }
      }
      if arguments.contains("--refresh-fixture") {
        var reads = 0
        return {
          reads += 1
          let json = """
            {"label":"Read \(reads)","tasks":[
              {"key":"1","name":"Check","project":"Orchard","workflows":["Issues"],
               "nextRun":"","schedule":"Weekly","status":"Paused","runs":[]}
            ]}
            """
          return try JSONDecoder().decode(Inventory.self, from: Data(json.utf8))
        }
      }
      guard arguments.contains("--local"),
        let url = URL(string: "http://127.0.0.1:4319/data")
      else { return nil }
      return {
        try JSONDecoder().decode(Inventory.self, from: await Transport().data(URLRequest(url: url)))
      }
    }
  }
#endif
