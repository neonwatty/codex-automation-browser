import Foundation
import Testing

@testable import BonsaiService

@Test func laterTurnsCannotReplaceOriginalResponse() throws {
  let start = """
    {"type":"session_meta","payload":{"id":"one","thread_source":"automation"}}
    {"type":"event_msg","payload":{"type":"task_started","turn_id":"first","started_at":500,\
    "turn_attribution":{"turn_id":"first","turn_trigger":"automation_cron_scheduled"}}}
    """
  func completion(_ summary: String) throws -> String {
    let text = """
      Execution — Completed
      Outcome — Informational
      Finding — Resolved
      Summary — \(summary)
      Evidence — All tests passed
      Recommended action — None
      Confidence — High
      Action taken — Reviewed checks
      Suggested automation — None
      Human action required — No
      Action owner — None
      """
    let json = try JSONSerialization.data(withJSONObject: [
      "type": "event_msg",
      "payload": ["type": "task_complete", "turn_id": "first", "last_agent_message": text],
    ])
    return "\n" + String(data: json, encoding: .utf8)! + "\n"
  }
  let end = try completion("Original")
  let later = try completion("Later")
  func read(_ value: String) -> String? {
    ScheduledResponse.parse(Data(value.utf8), thread: "one", created: 500000)?.summary
  }
  #expect(read(start + end + later) == "Original")
  #expect(read(start + end.replacingOccurrences(of: "first", with: "other") + later) == nil)
  #expect(read(start + "\n" + start + later) == nil)
  #expect(read(start.replacingOccurrences(of: "500", with: "100") + end) == nil)
  #expect(read(start.replacingOccurrences(of: "one", with: "two") + end) == nil)
  #expect(
    read(start.replacingOccurrences(of: "automation_cron_scheduled", with: "user") + end) == nil)
  #expect(read(start + "\ninvalid" + later) == nil)
  #expect(read(start + end.dropLast()) == nil)
}
