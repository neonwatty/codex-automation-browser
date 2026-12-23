import BonsaiKit
import Foundation

enum ScheduledResponse {
  /// No transcript is retained. Only the first scheduled turn can supply an outcome.
  static func read(
    home: URL, path: String, thread: String, created: Int64, budget: inout Int
  ) -> RunOutcome? {
    let file = URL(fileURLWithPath: path)
    let root = home.resolvingSymlinksInPath().path + "/"
    let resolved = file.resolvingSymlinksInPath().path
    guard UUID(uuidString: thread) != nil,
      resolved.hasPrefix(root + "sessions/") || resolved.hasPrefix(root + "archived_sessions/"),
      file.lastPathComponent.hasSuffix("-\(thread).jsonl")
    else { return nil }
    let descriptor = open(resolved, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
    guard descriptor >= 0 else { return nil }
    let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    defer { try? handle.close() }
    var info = stat()
    guard fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
      info.st_size > 0, info.st_size <= min(budget, 24 * 1024 * 1024)
    else { return nil }
    let length = Int(info.st_size)
    budget -= length
    guard let bytes = try? handle.read(upToCount: length), bytes.count == length else { return nil }
    return parse(bytes, thread: thread, created: created)
  }

  static func parse(_ data: Data, thread: String, created: Int64) -> RunOutcome? {
    var started: String?
    var metadata = false
    var cursor = data.startIndex
    let newline = Data([10])
    while let end = data.range(of: newline, in: cursor..<data.endIndex) {
      let line = data[cursor..<end.lowerBound]
      cursor = end.upperBound
      guard let (type, payload) = fields(line), !metadata || type != "session_meta" else {
        return nil
      }
      if !metadata {
        guard type == "session_meta", payload["id"] as? String == thread,
          payload["thread_source"] as? String == "automation"
        else { return nil }
        metadata = true
        continue
      }
      guard type == "event_msg" else { continue }
      switch payload["type"] as? String {
      case "task_started":
        guard started == nil, let turn = scheduledTurn(payload, created: created) else {
          return nil
        }
        started = turn
      case "user_message", "turn_aborted": return nil
      case "task_complete":
        return completed(payload, started: started)
      default: continue
      }
    }
    return nil
  }

  private static func fields(_ line: Data) -> (String, [String: Any])? {
    guard let item = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
      let type = item["type"] as? String, let payload = item["payload"] as? [String: Any]
    else { return nil }
    return (type, payload)
  }

  private static func completed(_ payload: [String: Any], started: String?) -> RunOutcome? {
    guard let started, payload["turn_id"] as? String == started,
      let message = payload["last_agent_message"] as? String
    else { return nil }
    return RunOutcome(message)
  }

  private static func scheduledTurn(_ payload: [String: Any], created: Int64) -> String? {
    guard let turn = payload["turn_id"] as? String, !turn.isEmpty,
      let attribution = payload["turn_attribution"] as? [String: Any],
      attribution["turn_trigger"] as? String == "automation_cron_scheduled",
      attribution["turn_id"] as? String == turn,
      let seconds = payload["started_at"] as? Int64, created > 0,
      abs(Double(seconds) - Double(created) / 1000) <= 60
    else { return nil }
    return turn
  }
}
