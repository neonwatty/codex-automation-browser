import Foundation
import Testing

@testable import Companion

@MainActor
@Test(arguments: [true, false])
func watchesWALCreationAndStops(directoryExists: Bool) async throws {
  let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  let directory = home.appending(path: "sqlite")
  let initial = directoryExists ? directory : home
  try FileManager.default.createDirectory(at: initial, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: home) }
  var changes = 0
  let monitor = ChangeMonitor(home: home) { changes += 1 }
  defer { monitor.stop() }
  if !directoryExists {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  }
  let wal = directory.appending(path: "codex.db-wal")
  try Data("first".utf8).write(to: wal)
  for _ in 0..<50 where changes == 0 { try await Task.sleep(for: .milliseconds(100)) }
  #expect(changes == 1)
  let handle = try FileHandle(forWritingTo: wal)
  try handle.write(contentsOf: Data("next".utf8))
  try handle.close()
  for _ in 0..<50 where changes == 1 { try await Task.sleep(for: .milliseconds(100)) }
  #expect(changes == 2)
  monitor.stop()
  try Data().write(to: wal)
  try await Task.sleep(for: .milliseconds(1200))
  #expect(changes == 2)
}
