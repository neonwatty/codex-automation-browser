import AuthenticationServices
import SwiftUI

@Observable @MainActor
final class BrowserStore {
  private let client = AccessClient()
  var inventory: Inventory?
  var loading = false
  var message: String?
  var local = false

  func load(login: WebAuthenticationSession? = nil) async {
    guard !loading else { return }
    message = nil
    loading = true
    defer { loading = false }
    do {
      #if DEBUG && targetEnvironment(simulator)
        if local, let url = URL(string: "http://127.0.0.1:4319/data") {
          inventory = try JSONDecoder().decode(
            Inventory.self, from: await Transport().data(URLRequest(url: url)))
          return
        }
      #endif
      if let login { try await client.authenticate(login) }
      inventory = try await client.inventory()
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

  func signOut() {
    client.disconnect()
    inventory = nil
    message = nil
  }
}
