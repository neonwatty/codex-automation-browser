import Foundation
import Hummingbird
import os

/// An opt-in history for the operator of one origin process. Never retain a request.
public final class RequestDiagnostics: Sendable {
  private struct Entry: Encodable, Sendable {
    let startedAtMs: Int64
    let durationMs: Double
    let status: Int
    let client: String
    let trigger: String
    let build: Int?
  }

  private let history = OSAllocatedUnfairLock(initialState: [Entry]())

  public init() {}

  func record(
    start: Date, elapsed: Duration, status: Int, headers: HTTPFields
  ) {
    let client = headers[.init("X-Bonsai-Client")!]
    let trigger = headers[.init("X-Bonsai-Trigger")!]
    let build = headers[.init("X-Bonsai-Build")!]
    let source = client == "ios" ? "ios" : client == "web" ? "web" : "unknown"
    let action: String
    switch (source, trigger) {
    case ("ios", "pull"), ("web", "pull"): action = "pull"
    case ("ios", "toolbar"): action = "toolbar"
    case ("web", "automatic"): action = "automatic"
    default: action = "unknown"
    }
    let number = build.flatMap { Int($0) }
    let validBuild =
      source == "ios" && number.map { (1...9999).contains($0) && String($0) == build } == true
    let time = elapsed.components
    let entry = Entry(
      startedAtMs: Int64(start.timeIntervalSince1970 * 1000),
      durationMs: Double(time.seconds) * 1000 + Double(time.attoseconds) / 1e15,
      status: status, client: source, trigger: action, build: validBuild ? number : nil)
    history.withLock {
      if $0.count == 256 { $0.removeFirst() }
      $0.append(entry)
    }
  }

  // Encode after releasing the lock. A slow or disconnected console cannot block HTTP.
  public func snapshot() throws -> Data {
    let entries = history.withLock { $0 }
    return try JSONEncoder().encode(entries)
  }
}
