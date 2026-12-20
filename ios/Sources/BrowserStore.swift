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
    defer { loading = false }
    do {
      inventory = try await read(login: login)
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

  private func read(login: WebAuthenticationSession?) async throws -> Inventory {
    #if DEBUG && targetEnvironment(simulator)
      if let simulatorRead { return try await simulatorRead() }
    #endif
    if let login { try await client.authenticate(login) }
    return try await client.inventory()
  }

  func signOut() {
    client.disconnect()
    inventory = nil
    updatedAt = nil
    message = nil
  }
}
