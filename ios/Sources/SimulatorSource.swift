#if DEBUG && targetEnvironment(simulator)
  import BonsaiKit
  import Foundation

  @MainActor
  enum SimulatorSource {
    static func reader(arguments: [String]) -> (() async throws -> Inventory)? {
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
