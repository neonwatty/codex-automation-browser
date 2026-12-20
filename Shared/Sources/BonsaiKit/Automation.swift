public struct Automation: Codable, Identifiable, Hashable, Sendable {
  public let key: String
  public let name: String
  public let project: String
  public let workflows: [String]
  public let nextRun: String
  public let schedule: String
  public let status: String
  public let runs: [Run]
  public var id: String { key }

  // The original mobile contract can omit the web detail fields.
  public let index: Int?
  public let repo: String?
  public let groupSource: String?
  public let frequency: String?
  public let workflowSource: String?
  public let mode: String?
  public let lastRun: String?
  public let nominalTarget: String?
  public let model: String?
  public let note: String?

  public init(
    key: String, name: String, project: String, workflows: [String],
    nextRun: String, schedule: String, status: String, runs: [Run],
    index: Int? = nil, repo: String? = nil, groupSource: String? = nil,
    frequency: String? = nil, workflowSource: String? = nil, mode: String? = nil,
    lastRun: String? = nil, nominalTarget: String? = nil, model: String? = nil, note: String? = nil
  ) {
    self.key = key
    self.name = name
    self.project = project
    self.workflows = workflows
    self.nextRun = nextRun
    self.schedule = schedule
    self.status = status
    self.runs = runs
    self.index = index
    self.repo = repo
    self.groupSource = groupSource
    self.frequency = frequency
    self.workflowSource = workflowSource
    self.mode = mode
    self.lastRun = lastRun
    self.nominalTarget = nominalTarget
    self.model = model
    self.note = note
  }

  public struct Run: Codable, Identifiable, Hashable, Sendable {
    public let key: String
    public let time: String
    public let title: String
    public let status: String
    public var id: String { key }

    public init(key: String, time: String, title: String, status: String) {
      self.key = key
      self.time = time
      self.title = title
      self.status = status
    }
  }

  // Keep the HTTP payload explicit. Internal fields must never be published by synthesis.
  public func encode(to encoder: Encoder) throws {
    var values = encoder.container(keyedBy: CodingKeys.self)
    try values.encode(key, forKey: .key)
    try values.encode(name, forKey: .name)
    try values.encode(project, forKey: .project)
    try values.encode(workflows, forKey: .workflows)
    try values.encode(nextRun, forKey: .nextRun)
    try values.encode(schedule, forKey: .schedule)
    try values.encode(status, forKey: .status)
    try values.encode(runs, forKey: .runs)
    try values.encodeIfPresent(index, forKey: .index)
    try values.encodeIfPresent(repo, forKey: .repo)
    try values.encodeIfPresent(groupSource, forKey: .groupSource)
    try values.encodeIfPresent(frequency, forKey: .frequency)
    try values.encodeIfPresent(workflowSource, forKey: .workflowSource)
    try values.encodeIfPresent(mode, forKey: .mode)
    try values.encodeIfPresent(lastRun, forKey: .lastRun)
    try values.encodeIfPresent(nominalTarget, forKey: .nominalTarget)
    try values.encodeIfPresent(model, forKey: .model)
    try values.encodeIfPresent(note, forKey: .note)
  }
}
