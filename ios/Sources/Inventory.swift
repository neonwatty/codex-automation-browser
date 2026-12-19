import Foundation

struct Inventory: Decodable {
  let tasks: [Automation]
  let label: String
  let zone: String

  func groups(byType: Bool) -> [String: [Automation]] {
    var groups: [String: [Automation]] = [:]
    for task in tasks {
      for name in byType ? task.workflows : [task.project] {
        groups[name, default: []].append(task)
      }
    }
    return groups
  }
}
