public struct StatusCounts: Equatable, Sendable {
  public let total: Int
  public let scheduled: Int
  public let paused: Int
  public var missing: Int { total - scheduled - paused }

  public init(_ tasks: [Automation]) {
    total = tasks.count
    paused = tasks.count { $0.status == "Paused" }
    scheduled = tasks.count { $0.status != "Paused" && !$0.nextRun.isEmpty }
  }
}
