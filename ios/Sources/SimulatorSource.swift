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

    static func reader(arguments: [String]) -> (() async throws -> Inventory)? {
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
