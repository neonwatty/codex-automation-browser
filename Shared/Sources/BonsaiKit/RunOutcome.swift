import Foundation

/// A projection of the first scheduled response. Never contains the conversation body.
public struct RunOutcome: Codable, Sendable, Equatable {
  public enum Placement: String, Codable, Sendable {
    case attention, report, digest
  }

  public let execution, outcome, finding, summary, evidence, confidence, action: String
  public let next, suggestion, human, owner: String?
  public let placement: Placement

  public init?(_ message: String) {
    let labels = [
      "Execution", "Outcome", "Finding", "Summary", "Evidence", "Recommended action",
      "Confidence", "Action taken", "Suggested automation", "Human action required", "Action owner",
    ]
    let block = message.replacingOccurrences(of: "\r\n", with: "\n")
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .components(separatedBy: "\n\n")[0]
    let lines = block.components(separatedBy: "\n")
    guard lines.count == labels.count || lines.count == 9 else { return nil }
    var values = [String]()
    for (label, line) in zip(labels, lines) {
      let prefix = label + " — "
      guard line.hasPrefix(prefix) else { return nil }
      let value = line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
      guard !value.isEmpty, value.utf8.count <= 2048 else { return nil }
      values.append(value)
    }
    execution = values[0]
    outcome = values[1]
    finding = values[2]
    summary = values[3]
    evidence = values[4]
    next = values[5] == "None" ? nil : values[5]
    confidence = values[6]
    action = values[7]
    suggestion = values[8] == "None" ? nil : values[8]
    human = values.count == 11 ? values[9] : nil
    owner = values.count == 11 ? values[10] : nil

    let quiet =
      outcome == "Uneventful" && execution == "Completed" && confidence == "High"
      && finding == "None" && next == nil && suggestion == nil && human == "No" && owner == "None"
    if outcome == "Needs attention" || human == "Yes" || owner == "User" || execution == "Blocked" {
      placement = .attention
    } else if quiet {
      placement = .digest
    } else {
      placement = .report
    }
  }

  // Publish only the fields approved for the owner response.
  public func encode(to encoder: Encoder) throws {
    var values = encoder.container(keyedBy: CodingKeys.self)
    try values.encode(execution, forKey: .execution)
    try values.encode(outcome, forKey: .outcome)
    try values.encode(finding, forKey: .finding)
    try values.encode(summary, forKey: .summary)
    try values.encode(evidence, forKey: .evidence)
    try values.encode(confidence, forKey: .confidence)
    try values.encode(action, forKey: .action)
    try values.encodeIfPresent(next, forKey: .next)
    try values.encodeIfPresent(suggestion, forKey: .suggestion)
    try values.encodeIfPresent(human, forKey: .human)
    try values.encodeIfPresent(owner, forKey: .owner)
    try values.encode(placement, forKey: .placement)
  }
}

public struct RunRecord: Codable, Sendable {
  public let taskKey, runKey: String
  public let original: RunOutcome?
  public let inboxSummary: String?

  public init(taskKey: String, runKey: String, original: RunOutcome?, inboxSummary: String?) {
    self.taskKey = taskKey
    self.runKey = runKey
    self.original = original
    self.inboxSummary = original == nil ? inboxSummary.map { String($0.prefix(500)) } : nil
  }

  // Publish only the fields approved for the owner response.
  public func encode(to encoder: Encoder) throws {
    var values = encoder.container(keyedBy: CodingKeys.self)
    try values.encode(taskKey, forKey: .taskKey)
    try values.encode(runKey, forKey: .runKey)
    try values.encodeIfPresent(original, forKey: .original)
    try values.encodeIfPresent(inboxSummary, forKey: .inboxSummary)
  }
}
