import BonsaiKit
import Foundation
import Testing

private let quiet = """
  Execution — Completed
  Outcome — Uneventful
  Finding — None
  Summary — No new issues.
  Evidence — Checked all open items.
  Recommended action — None
  Confidence — High
  Action taken — Checked the queue.
  Suggested automation — None
  Human action required — No
  Action owner — None
  """

@Test func digestRequiresExplicitAgreement() throws {
  let result = try #require(RunOutcome(quiet + "\n\nPrivate details"))
  #expect(result.placement == .digest)
  #expect(result.summary == "No new issues.")
  for (key, value) in [
    ("Completed", "Partial"), ("High", "Low"), ("Uneventful", "Informational"),
    ("Finding — None", "Finding — Resolved"), ("owner — None", "owner — Automation"),
    ("Suggested automation — None", "Suggested automation — Review deliveries"),
    ("Recommended action — None", "Recommended action — Check again tomorrow"),
    ("required — No", "required — Uncertain"),
  ] {
    #expect(RunOutcome(quiet.replacingOccurrences(of: key, with: value))?.placement == .report)
  }
  for (key, value) in [
    ("Completed", "Blocked"), ("Uneventful", "Needs attention"),
    ("required — No", "required — Yes"), ("owner — None", "owner — User"),
  ] {
    #expect(RunOutcome(quiet.replacingOccurrences(of: key, with: value))?.placement == .attention)
  }
  #expect(RunOutcome(quiet.components(separatedBy: "\nHuman")[0])?.placement == .report)
  #expect(RunOutcome("No new issues") == nil)
  #expect(RunOutcome(quiet + "\nOutcome — Needs attention") == nil)
  #expect(RunOutcome(quiet.replacingOccurrences(of: "Evidence", with: "Summary")) == nil)
}

@Test func reportPayloadKeepsSourcesSeparate() throws {
  let records = [
    RunRecord(
      taskKey: "a", runKey: "one", original: RunOutcome(quiet), inboxSummary: "Later reply"),
    RunRecord(
      taskKey: "a", runKey: "two", original: nil, inboxSummary: String(repeating: "x", count: 501)),
  ]
  let data = try JSONEncoder().encode(records)
  let results = try JSONDecoder().decode([RunRecord].self, from: data)
  #expect(results.map(\.runKey) == ["one", "two"])
  #expect(results[0].original?.action == "Checked the queue.")
  #expect(results[0].inboxSummary == nil)
  #expect(results[1].original == nil)
  #expect(results[1].inboxSummary?.count == 500)
}
