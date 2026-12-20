import Foundation
import SQLite3
import Testing

@testable import BonsaiService

@Test(arguments: ["replace", "writer", "oversize"])
func rejectsUnstableOrOversizedImage(change: String) throws {
  let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: home) }
  let file = home.appending(path: "fixture.db")
  var connection: OpaquePointer?
  try #require(sqlite3_open(file.path, &connection) == SQLITE_OK)
  var persist: Int32 = 0
  try #require(
    sqlite3_file_control(connection, "main", SQLITE_FCNTL_PERSIST_WAL, &persist) == SQLITE_OK)
  let result = sqlite3_exec(
    connection, "PRAGMA journal_mode=WAL; CREATE TABLE demo(i)", nil, nil, nil)
  try #require(sqlite3_close(connection) == SQLITE_OK)
  try #require(result == SQLITE_OK)
  try #require(!FileManager.default.fileExists(atPath: file.path + "-wal"))
  try #require(!FileManager.default.fileExists(atPath: file.path + "-shm"))
  if change == "oversize" {
    let handle = try FileHandle(forWritingTo: file)
    try handle.truncate(atOffset: 67_108_865)
    try handle.close()
  }
  var entered = false
  do {
    _ = try ColdDatabase.readIfClosed(file.path) { _ in
      entered = true
      if change == "replace" {
        try Data(contentsOf: file).write(to: file, options: .atomic)
      } else if change == "writer" {
        try Data().write(to: home.appending(path: "fixture.db-wal"))
      }
      return true
    }
    Issue.record("Unexpected stable result")
  } catch ColdDatabase.Failure.unavailable {
    #expect(entered == (change != "oversize"))
  }
}

@Test(arguments: ["replace", "writer", "journal", "partial"])
func largeThreadReadRejectsRacingChanges(change: String) throws {
  let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: home) }
  let file = home.appending(path: "fixture.db")
  var connection: OpaquePointer?
  try #require(sqlite3_open(file.path, &connection) == SQLITE_OK)
  var persist: Int32 = 0
  try #require(
    sqlite3_file_control(connection, "main", SQLITE_FCNTL_PERSIST_WAL, &persist) == SQLITE_OK)
  let result = sqlite3_exec(
    connection, "PRAGMA journal_mode=WAL; CREATE TABLE demo(i)", nil, nil, nil)
  try #require(sqlite3_close(connection) == SQLITE_OK)
  try #require(result == SQLITE_OK)
  let handle = try FileHandle(forWritingTo: file)
  try handle.truncate(atOffset: 67_108_864 + 4096)
  try handle.close()
  if change == "partial" { try Data().write(to: home.appending(path: "fixture.db-shm")) }
  var writer: OpaquePointer?
  defer { sqlite3_close(writer) }
  var entered = false
  do {
    _ = try ColdDatabase.readLargeThreads(file.path) { database in
      entered = true
      try #require(sqlite3_exec(database, "SELECT * FROM demo", nil, nil, nil) == SQLITE_OK)
      #expect(sqlite3_exec(database, "DROP TABLE demo", nil, nil, nil) == SQLITE_READONLY)
      switch change {
      case "replace":
        try Data().write(to: file, options: .atomic)
      case "writer":
        try #require(sqlite3_open(file.path, &writer) == SQLITE_OK)
        try #require(sqlite3_exec(writer, "INSERT INTO demo VALUES(1)", nil, nil, nil) == SQLITE_OK)
      default:
        try Data().write(to: home.appending(path: "fixture.db-journal"))
      }
      return true
    }
    Issue.record("Unexpected stable result")
  } catch ColdDatabase.Failure.unavailable {
    #expect(entered == (change != "partial"))
  }
}
