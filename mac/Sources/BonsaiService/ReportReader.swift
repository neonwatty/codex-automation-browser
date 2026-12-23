import BonsaiKit
import Foundation
import GRDB

extension LocalReader {
  private struct Execution: Decodable, FetchableRecord {
    let task, thread: String
    let created: Int64
    let summary: String?
    let standalone: Bool
  }

  func reports() throws -> [RunRecord] {
    let rows = try query("sqlite/codex.db") { database in
      try Execution.fetchAll(
        database,
        sql: """
          SELECT r.automation_id AS task, r.thread_id AS thread, r.created_at AS created,
            substr(r.inbox_summary, 1, 500) AS summary, coalesce(a.kind = 'cron', 0) AS standalone
          FROM automation_runs r JOIN automations a ON r.automation_id = a.id
          WHERE r.thread_id IS NOT NULL AND r.created_at IS NOT NULL
          ORDER BY r.created_at DESC, r.thread_id LIMIT 80
          """)
    }
    let paths: [String: String] =
      (try? query("state_5.sqlite") { database in
        let statement = try database.makeStatement(
          sql: "SELECT rollout_path FROM threads WHERE id=?")
        var paths = [String: String]()
        for row in rows where row.standalone {
          paths[row.thread] = try String.fetchOne(statement, arguments: [row.thread])
        }
        return paths
      }) ?? [:]
    var budget = 64 * 1024 * 1024
    return rows.map { row in
      let original = paths[row.thread].flatMap {
        ScheduledResponse.read(
          home: home, path: $0, thread: row.thread, created: row.created, budget: &budget)
      }
      return RunRecord(
        taskKey: opaque(row.task), runKey: opaque(row.thread), original: original,
        inboxSummary: row.summary)
    }
  }

  func prompt(key: String) throws -> String? {
    try query("sqlite/codex.db") { database in
      let ids = try String.fetchAll(database, sql: "SELECT id FROM automations")
      guard let id = ids.first(where: { opaque($0) == key }) else { return nil }
      return try String.fetchOne(
        database,
        sql: """
          SELECT prompt FROM automations
          WHERE id=? AND length(CAST(prompt AS BLOB)) BETWEEN 1 AND 32768
          """, arguments: [id])
    }
  }
}
