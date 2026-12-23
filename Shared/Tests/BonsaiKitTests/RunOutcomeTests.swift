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
