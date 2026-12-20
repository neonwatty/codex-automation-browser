import Foundation
import Testing

@testable import BonsaiService

@Test func missingStaysMissing() throws {
  let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(
    at: home.appending(path: "sqlite"), withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: home) }
  #expect(throws: (any Error).self) { try LocalReader(home: home).read() }
  #expect(!FileManager.default.fileExists(atPath: home.appending(path: "sqlite/codex.db").path))
}

@Test func stopReleasesListener() async throws {
  let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: root) }
  for asset in ["app.js", "styles.css", "index.html"] {
    try Data("ok".utf8).write(to: root.appending(path: asset))
  }
  let server = try Server(reader: InventorySource(LocalReader(home: root)), web: root)
  let (ports, output) = AsyncStream<Int>.makeStream()
  let task = Task {
    defer { output.finish() }
    try await server.run { port in output.yield(port) }
  }
  defer { task.cancel() }
  var iterator = ports.makeAsyncIterator()
  let port = try #require(await iterator.next())
  let url = try #require(URL(string: "http://127.0.0.1:\(port)/app.js"))
  let session = URLSession(configuration: .ephemeral)
  let (data, response) = try await session.data(from: url)
  #expect((response as? HTTPURLResponse)?.statusCode == 200)
  #expect(String(data: data, encoding: .utf8) == "ok")
  task.cancel()
  _ = await task.result
  await #expect(throws: URLError.self) { try await session.data(from: url) }
}
