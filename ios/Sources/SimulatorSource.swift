#if DEBUG && targetEnvironment(simulator)
  import Foundation

  @MainActor
  enum SimulatorSource {
    static func reader(arguments: [String]) -> (() async throws -> Inventory)? {
      if arguments.contains("--refresh-fixture") {
        var reads = 0
        return {
          reads += 1
          let task = Automation(
            key: "1", name: "Check", project: "Orchard", workflows: ["Issues"],
            nextRun: "", schedule: "Weekly", status: "Paused", runs: [])
          return Inventory(tasks: [task], label: "Read \(reads)", zone: "UTC")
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
