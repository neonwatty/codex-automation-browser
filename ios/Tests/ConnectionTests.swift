import Foundation
import Testing

@testable import AutomationBrowser

@MainActor
struct ConnectionTests {
  #if DEBUG && targetEnvironment(simulator)
    @Test func refreshDuringReadDoesNotStartAnotherRequest() async {
      let store = BrowserStore()
      var reads = 0
      store.simulatorRead = { [weak store] in
        reads += 1
        if reads == 1 {
          await store?.load()
          #expect(store?.loading == true)
          #expect(store?.updatedAt == nil)
        }
        return .init(tasks: [], label: "Fresh", zone: "UTC")
      }

      await store.load()
      #expect(reads == 1)
      #expect(store.inventory?.label == "Fresh")
      #expect(store.updatedAt != nil)
      #expect(!store.loading)
    }
  #endif

  @Test func loginRefreshRetryAndExpiry() async throws {
    let host = "automation.example.org"
    let origin = "https://" + host
    let key = "publicClient." + origin
    UserDefaults.standard.removeObject(forKey: key)
    defer { UserDefaults.standard.removeObject(forKey: key) }
    var calls: [String] = []
    let client = AccessClient(host: host) { request in
      let path = try #require(request.url?.path)
      calls.append(path)
      switch path {
      case "/.well-known/oauth-authorization-server":
        return try JSONSerialization.data(withJSONObject: [
          "authorization_endpoint": origin + "/auth",
          "token_endpoint": origin + "/token",
          "registration_endpoint": origin + "/register",
        ])
      case "/register":
        #expect(request.httpMethod == "POST")
        return Data(#"{"client_id":"fixture"}"#.utf8)
      case "/token":
        return try Self.tokenResponse(request)
      case "/data":
        return try Self.inventoryResponse(
          request, origin: origin, attempt: calls.count(where: { $0 == "/data" }))
      default: throw Transport.Failure.configuration
      }
    }
    try await client.authorize { url in
      let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
      let state = try #require(items.first(where: { $0.name == "state" })?.value)
      #expect(items.contains(URLQueryItem(name: "resource", value: origin)))
      #expect(items.contains(URLQueryItem(name: "code_challenge_method", value: "S256")))
      return try #require(URL(string: AccessClient.callback + "?code=sample%2Bcode&state=" + state))
    }
    let store = BrowserStore(client: client)
    await store.load()
    #expect(store.inventory?.label == "First")
    let initial = try #require(store.updatedAt)

    await store.load()
    #expect(store.inventory?.label == "First")
    #expect(store.updatedAt == initial)
    #expect(store.message != nil)
    #expect(!store.loading)

    await store.load()
    #expect(store.inventory?.label == "Latest")
    #expect(store.message == nil)

    await store.load()
    #expect(store.inventory == nil)
    #expect(store.updatedAt == nil)
    #expect(store.message == "Sign in again to refresh.")
    await #expect(throws: Transport.Failure.self) { try await client.inventory() }
    #expect(
      calls == ["/.well-known/oauth-authorization-server", "/register", "/token"]
        + Array(repeating: "/data", count: 4))
  }

  private static func tokenResponse(_ request: URLRequest) throws -> Data {
    let body = try #require(request.httpBody)
    let form = try #require(String(data: body, encoding: .utf8))
    #expect(form.contains("code_verifier="))
    #expect(form.contains("code=sample%2Bcode"))
    return Data(#"{"access_token":"fixture-access"}"#.utf8)
  }

  private static func inventoryResponse(
    _ request: URLRequest, origin: String, attempt: Int
  ) throws -> Data {
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer fixture-access")
    #expect(request.url?.absoluteString == origin + "/data")
    #expect(request.httpMethod == "GET")
    switch attempt {
    case 1: return Data(#"{"label":"First","zone":"UTC","tasks":[]}"#.utf8)
    case 2: throw Transport.Failure.unavailable
    case 3: return Data(#"{"label":"Latest","zone":"UTC","tasks":[]}"#.utf8)
    default: throw Transport.Failure.access
    }
  }
}
