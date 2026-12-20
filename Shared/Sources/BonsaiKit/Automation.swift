public struct Automation: Decodable, Identifiable, Hashable, Sendable {
  public let key: String
  public let name: String
  public let project: String
  public let workflows: [String]
  public let nextRun: String
  public let schedule: String
  public let status: String
  public let runs: [Run]
  public var id: String { key }

  public struct Run: Decodable, Identifiable, Hashable, Sendable {
    public let key: String
    public let time: String
    public let title: String
    public let status: String
    public var id: String { key }
  }
}
