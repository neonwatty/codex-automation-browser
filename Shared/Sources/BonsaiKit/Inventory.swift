import Foundation

public struct Inventory: Codable, Sendable, Equatable {
  public let tasks: [Automation]
  public let label: String
  public let zone: String?
  public let today: String?
  public let live: Bool?
  public let icons: [String: [String]]?

  public init(
    tasks: [Automation], label: String, zone: String, today: String? = nil,
    live: Bool? = nil, icons: [String: [String]]? = nil
  ) {
    self.tasks = tasks
    self.label = label
    self.zone = zone
    self.today = today
    self.live = live
    self.icons = icons
  }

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

  // Keep the HTTP payload explicit. Internal fields must never be published by synthesis.
  public func encode(to encoder: Encoder) throws {
    var values = encoder.container(keyedBy: CodingKeys.self)
    try values.encode(tasks, forKey: .tasks)
    try values.encode(label, forKey: .label)
    try values.encodeIfPresent(zone, forKey: .zone)
    try values.encodeIfPresent(today, forKey: .today)
    try values.encodeIfPresent(live, forKey: .live)
    try values.encodeIfPresent(icons, forKey: .icons)
  }
}
