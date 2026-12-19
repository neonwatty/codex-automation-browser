import Foundation
import Testing

@testable import AutomationBrowser

@MainActor
struct ConnectionTests {
  @Test func loginAndFetch() async throws {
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
        let body = try #require(request.httpBody)
        let form = String(decoding: body, as: UTF8.self)
        #expect(form.contains("code_verifier="))
        #expect(form.contains("code=sample%2Bcode"))
        return Data(#"{"access_token":"fixture-access"}"#.utf8)
      case "/data":
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer fixture-access")
        return Data(#"{"label":"Sample","zone":"UTC","tasks":[]}"#.utf8)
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
    let inventory = try await client.inventory()
    #expect(inventory.label == "Sample")
    client.disconnect()
    await #expect(throws: Transport.Failure.self) { try await client.inventory() }
    #expect(calls == ["/.well-known/oauth-authorization-server", "/register", "/token", "/data"])
  }
}
