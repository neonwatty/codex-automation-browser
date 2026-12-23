import BonsaiKit
import CryptoKit
import Foundation
import GRDB
import SQLite3

public struct LocalReader: Sendable {
  public let home: URL
  public let zone: String
  public let labelsFile: URL?

  public static var defaultHome: URL {
    if let path = ProcessInfo.processInfo.environment["CODEX_HOME"], !path.isEmpty {
      return URL(fileURLWithPath: path)
    }
    return FileManager.default.homeDirectoryForCurrentUser.appending(path: ".codex")
  }

  public init(
    home: URL = defaultHome, zone: String = TimeZone.current.identifier,
    labelsFile: URL? = nil
  ) {
    self.home = home
    self.zone = zone
    self.labelsFile = labelsFile
  }

  enum Failure: Error { case timezone, status, icons }

  public func read(now: Date = .now) throws -> Inventory {
    guard let timeZone = TimeZone(identifier: zone) else { throw Failure.timezone }
    let labels =
      try labelsFile.map {
        try JSONDecoder().decode(Labels.self, from: Data(contentsOf: $0))
      } ?? Labels()
    // The browser interpolates the two icon identifiers into markup and CSS.
    for icon in labels.icons?.values ?? [:].values {
      guard icon.count == 2, icon.allSatisfy({ $0.wholeMatch(of: /[a-zA-Z0-9_-]+/) != nil })
      else { throw Failure.icons }
    }
    let (tasks, runs) = try rows()
    let folders = threadFolders(tasks)
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    func stamp(_ milliseconds: Int64?) -> String {
      guard let milliseconds else { return "" }
      return formatter.string(from: Date(timeIntervalSince1970: Double(milliseconds) / 1000))
    }
    var history = [String: [Automation.Run]]()
    for run in runs {
      let status = run.status.lowercased().replacingOccurrences(of: "_", with: " ")
      history[run.automationId, default: []].append(
        .init(
          key: opaque(run.threadId), time: stamp(run.createdAt), title: run.inboxTitle ?? "",
          status: status.prefix(1).uppercased() + status.dropFirst()))
    }
    let items = try tasks.enumerated().map { index, row in
      guard ["PAUSED", "ACTIVE"].contains(row.status) else { throw Failure.status }
      let paths = try JSONDecoder().decode([String].self, from: Data((row.cwds ?? "[]").utf8))
      let group = labels.group(
        paths: paths, threadFolder: row.targetThreadId.flatMap { folders[$0] })
      let key = opaque(row.id)
      let rule = Schedule.describe(row.rrule)
      let tags = labels.tags?[key]
      let paused = row.status == "PAUSED"
      let start = paused ? "" : stamp(row.nextRunAt)
      return Automation(
        key: key, name: row.name, project: group.project,
        workflows: tags ?? Labels.workflows(row.name), nextRun: start, schedule: rule.label,
        status: paused ? "Paused" : start.isEmpty ? "No next run" : "Scheduled",
        runs: history[row.id] ?? [], index: index, repo: group.repo, groupSource: group.source,
        frequency: rule.frequency, workflowSource: tags == nil ? "Task name" : "Local tags",
        mode: row.kind == "heartbeat" ? "Follow-up" : row.kind == "cron" ? "Standalone" : "Other",
        lastRun: stamp(row.lastRunAt),
        nominalTarget: start.isEmpty ? "" : stamp(row.nextRunNominalAt),
        model: row.model ?? "", note: "")
    }
    let timestamp = formatter.string(from: now)
    return Inventory(
      tasks: items, label: "Read \(timestamp) · \(zone)", zone: zone,
      today: String(timestamp.prefix(10)), live: true, icons: labels.icons ?? [:])
  }

  private func rows() throws -> ([TaskRow], [RunRow]) {
    try query("sqlite/codex.db") { database in
      let tasks = try TaskRow.fetchAll(
        database,
        sql: """
          SELECT id,name,kind,status,cwds,target_thread_id AS targetThreadId,rrule,model,
                 next_run_at AS nextRunAt,
                 next_run_nominal_at AS nextRunNominalAt,last_run_at AS lastRunAt
          FROM automations ORDER BY name,id
          """)
      let runs = try RunRow.fetchAll(
        database,
        sql: """
          SELECT automation_id AS automationId,thread_id AS threadId,created_at AS createdAt,
                 status,inbox_title AS inboxTitle
          FROM automation_runs ORDER BY created_at DESC,thread_id
          """)
      return (tasks, runs)
    }
  }

  func opaque(_ id: String) -> String {
    SHA256.hash(data: Data(id.utf8)).map { String(format: "%02x", $0) }.joined()
  }

  func query<T>(_ path: String, _ body: (Database) throws -> T) throws -> T {
    let source = home.appending(path: path).path
    if let result = try ColdDatabase.readIfClosed(source, body) { return result }
    var config = Configuration()
    config.readonly = true
    config.busyMode = .timeout(0.25)
    config.prepareDatabase { database in try database.execute(sql: "PRAGMA query_only=ON") }
    let queue = try DatabaseQueue(path: source, configuration: config)
    defer { try? queue.close() }
    return try queue.read(body)
  }

  private func threadFolders(_ tasks: [TaskRow]) -> [String: String] {
    let ids = Set(tasks.compactMap { $0.kind == "heartbeat" ? $0.targetThreadId : nil })
    return threadValues(ids, sql: "SELECT cwd FROM threads WHERE id=?")
  }

  func threadValues(_ ids: Set<String>, sql: String) -> [String: String] {
    guard !ids.isEmpty else { return [:] }
    let file = "state_5.sqlite"
    do {
      let path = home.appending(path: file).path
      let large = try ColdDatabase.readLargeThreads(path) { database in
        try indexedValues(database, sql: sql, ids: ids)
      }
      if let large { return large }
      return try query(file) { database in
        let lookup = try database.makeStatement(sql: sql)
        var values = [String: String]()
        for id in ids where !id.isEmpty {
          values[id] = try String.fetchOne(lookup, arguments: [id])
        }
        return values
      }
    } catch { return [:] }
  }

  private func indexedValues(
    _ database: OpaquePointer, sql: String, ids: Set<String>
  ) throws -> [String: String] {
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else {
      throw ColdDatabase.Failure.unavailable
    }
    var values = [String: String]()
    for id in ids where !id.isEmpty {
      try id.withCString { bytes in
        defer {
          sqlite3_reset(statement)
          sqlite3_clear_bindings(statement)
        }
        guard sqlite3_bind_text(statement, 1, bytes, Int32(id.utf8.count), nil) == SQLITE_OK
        else { throw ColdDatabase.Failure.unavailable }
        switch sqlite3_step(statement) {
        case SQLITE_DONE: return
        case SQLITE_ROW:
          if sqlite3_column_type(statement, 0) == SQLITE_NULL { return }
          guard let text = sqlite3_column_text(statement, 0) else {
            throw ColdDatabase.Failure.unavailable
          }
          let length = Int(sqlite3_column_bytes(statement, 0))
          let buffer = UnsafeBufferPointer(start: text, count: length)
          guard let value = String(bytes: buffer, encoding: .utf8) else {
            throw ColdDatabase.Failure.unavailable
          }
          values[id] = value
        default: throw ColdDatabase.Failure.unavailable
        }
      }
    }
    return values
  }
}

private struct TaskRow: FetchableRecord, Decodable {
  let id, name, status: String
  let kind, cwds, targetThreadId, rrule, model: String?
  let nextRunAt, nextRunNominalAt, lastRunAt: Int64?
}

private struct RunRow: FetchableRecord, Decodable {
  let automationId, threadId, status: String
  let createdAt: Int64?
  let inboxTitle: String?
}
