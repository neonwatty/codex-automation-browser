import BonsaiKit
import Foundation

/// Serialize reads away from the main actor and HTTP event loops. Retain no snapshot.
public actor InventorySource {
  private let reader: LocalReader
  private let report: Report

  public typealias Report = @Sendable (StatusCounts?) -> Void

  public init(_ reader: LocalReader, report: @escaping Report = { _ in }) {
    self.reader = reader
    self.report = report
  }

  public func json() throws -> Data {
    do {
      let value = try reader.read()
      // The existing browser compares serialized tasks to skip unchanged renders.
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.sortedKeys]
      let data = try encoder.encode(value)
      report(StatusCounts(value.tasks))
      return data
    } catch {
      report(nil)
      throw error
    }
  }

  func reports() throws -> Data {
    try JSONEncoder().encode(reader.reports())
  }

  func instructions(key: String) throws -> Data? {
    guard let prompt = try reader.prompt(key: key) else { return nil }
    return try JSONEncoder().encode(["prompt": prompt])
  }
}
