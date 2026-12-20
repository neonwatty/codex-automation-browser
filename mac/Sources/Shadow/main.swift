import BonsaiService
import Foundation

let env = ProcessInfo.processInfo.environment
func file(_ name: String) throws -> URL? {
  guard let path = env[name] else { return nil }
  guard path.hasPrefix("/") else { throw Invalid.input }
  return URL(fileURLWithPath: path)
}
enum Invalid: Error { case input }

do {
  let reader = LocalReader(
    zone: env["BONSAI_ZONE"] ?? TimeZone.current.identifier,
    labelsFile: try file("BONSAI_LABELS"))
  switch Array(CommandLine.arguments.dropFirst()) {
  case ["compare"]:
    // Return to the parity runner over an inherited pipe only. Never log inventory.
    var info = stat()
    guard fstat(3, &info) == 0,
      (info.st_mode & S_IFMT) == S_IFIFO || (info.st_mode & S_IFMT) == S_IFSOCK,
      let input = env["BONSAI_NOW"], let milliseconds = Int64(input)
    else { throw Invalid.input }
    let now = Date(timeIntervalSince1970: Double(milliseconds) / 1000)
    let data = try JSONEncoder().encode(reader.read(now: now))
    try FileHandle(fileDescriptor: 3).write(contentsOf: data)
  case ["serve"], ["origin"]:
    let access = try file("BONSAI_ACCESS")
    guard (CommandLine.arguments[1] == "origin") == (access != nil),
      let port = Int(env["BONSAI_PORT"] ?? "0")
    else { throw Invalid.input }
    let server = try Server(
      reader: InventorySource(reader), web: URL(fileURLWithPath: "dist"),
      accessFile: access)
    try await server.run(port: port) { bound in
      FileHandle.standardOutput.write(Data("Listening on 127.0.0.1:\(bound)\n".utf8))
    }
  default: throw Invalid.input
  }
} catch {
  FileHandle.standardError.write(
    Data("Bonsai failed. Check mode, local files, settings and port.\n".utf8))
  exit(1)
}
