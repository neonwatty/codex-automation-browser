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
