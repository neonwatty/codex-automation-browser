import AuthenticationServices
import BonsaiKit
// WebAuthenticationSession requires both SwiftUI and AuthenticationServices.
// swiftlint:disable:next unused_import
import SwiftUI

@Observable @MainActor
final class BrowserStore {
  private let client: AccessClient
  private(set) var inventory: Inventory?
  private(set) var updatedAt: Date?
  private(set) var loading = false
  private(set) var message: String?

  private var session = UUID()
  private(set) var reportNotice: String?
  var mailbox = RunMailbox(reports: [])
  private(set) var coverage = [CoverageItem]()
  private var scope = [String: CoverageItem.Status]()

  var sample: Bool {
    #if DEBUG && targetEnvironment(simulator)
      local && ProcessInfo.processInfo.arguments.contains(RunSamples.argument)
    #else
      false
    #endif
  }

  var runZone: String { sample ? "MST" : inventory?.zone ?? "" }

  var showsReports: Bool { sample || inventory?.live == true }

  func setScope(_ item: CoverageItem, to choice: CoverageItem.Status) {
    guard let inventory, !sample, item.matches.isEmpty, item.source == nil,
      [.unknown, .gap, .excluded].contains(choice)
    else { return }
    scope[item.id] = choice
    coverage = CoverageItem.catalog(inventory, reports: mailbox.reports, scope: scope)
  }

  func task(_ key: String?) -> Automation? {
    inventory?.tasks.first { $0.key == key }
  }

  func prompt(_ key: String) async -> String? {
    #if DEBUG && targetEnvironment(simulator)
      if local && ProcessInfo.processInfo.arguments.contains("--owner-fixture") {
        return "Review reliability. Local fixes allowed."
      }
    #endif
    guard !local, inventory?.tasks.contains(where: { $0.key == key }) == true else { return nil }
    let token = session
    do {
      let result = try await client.prompt(key)
      return token == session ? result : nil
    } catch Transport.Failure.access {
      if token == session {
        signOut()
        message = "Sign in again to refresh."
      }
    } catch { return nil }
    return nil
  }

  init(client: AccessClient = AccessClient()) {
    self.client = client
  }

  #if DEBUG && targetEnvironment(simulator)
    var simulatorRead: (() async throws -> Inventory)?
    var local: Bool { simulatorRead != nil }
  #else
    var local: Bool { false }
  #endif

  func load(login: WebAuthenticationSession? = nil) async {
    guard !loading else { return }
    message = nil
    loading = true
    let token = session
    defer { loading = false }
    do {
      let value = try await read(login: login)
      guard token == session else { return }
      let records = try await reports(value)
      guard token == session else { return }
      inventory = value
      reportNotice = records == nil ? "Reports unavailable. Showing run titles only." : nil
      update(value, records: records ?? [])
      updatedAt = .now
    } catch Transport.Failure.access {
      signOut()
      message =
        login == nil ? "Sign in again to refresh." : "Access denied or Managed OAuth unavailable."
    } catch Transport.Failure.configuration {
      message = "Check the configured Cloudflare Access host."
    } catch {
      message = "Couldn’t update automations. Check the connection and try again."
    }
  }

  private func reports(_ value: Inventory) async throws -> [RunRecord]? {
    #if DEBUG && targetEnvironment(simulator)
      if local && ProcessInfo.processInfo.arguments.contains("--owner-fixture") {
        return SimulatorSource.ownerRecords
      }
    #endif
    guard value.live == true, !local else { return [] }
    do { return try await client.reports() } catch Transport.Failure.access {
      throw Transport.Failure.access
    } catch { return nil }
  }

  private func update(_ value: Inventory, records: [RunRecord]) {
    #if DEBUG && targetEnvironment(simulator)
      if sample {
        if mailbox.reports.isEmpty { mailbox = RunMailbox(reports: RunSamples.reports) }
        coverage = CoverageItem.all
        return
      }
    #endif
    mailbox.refresh(value, records: records)
    coverage = CoverageItem.catalog(value, reports: mailbox.reports, scope: scope)
  }

  private func read(login: WebAuthenticationSession?) async throws -> Inventory {
    #if DEBUG && targetEnvironment(simulator)
      if let simulatorRead { return try await simulatorRead() }
    #endif
    if let login { try await client.authenticate(login) }
    return try await client.inventory()
  }

  func signOut() {
    session = UUID()
    mailbox = RunMailbox(reports: [])
    coverage = []
    scope = [:]
    reportNotice = nil
    client.disconnect()
    inventory = nil
    updatedAt = nil
    message = nil
  }
}
