import Foundation

public struct Inventory: Decodable, Sendable {
  public let tasks: [Automation]
  public let label: String

  public func groups(byType: Bool) -> [String: [Automation]] {
    var groups: [String: [Automation]] = [:]
    for task in tasks {
      for name in byType ? task.workflows : [task.project] {
        groups[name, default: []].append(task)
      }
    }
    return groups
  }

  public static func names(in groups: [String: [Automation]], matching query: String) -> [String] {
    let counts = groups.mapValues { StatusCounts($0).scheduled }
    return counts.keys.filter { query.isEmpty || $0.localizedStandardContains(query) }
      .sorted { lhs, rhs in
        let leftCount = counts[lhs] ?? 0
        let rightCount = counts[rhs] ?? 0
        if leftCount == rightCount { return lhs.localizedStandardCompare(rhs) == .orderedAscending }
        return leftCount > rightCount
      }
  }
}
