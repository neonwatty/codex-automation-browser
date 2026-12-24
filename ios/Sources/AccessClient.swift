import AuthenticationServices
import BonsaiKit
import CryptoKit
import Foundation
// WebAuthenticationSession requires both SwiftUI and AuthenticationServices.
// swiftlint:disable:next unused_import
import SwiftUI

@MainActor
final class AccessClient {
  typealias Failure = Transport.Failure
  static let scheme = "com.automationbrowser.mobile"
  static let callback = scheme + ":/oauth/callback"
  private let host: String
  private let send: @MainActor (URLRequest) async throws -> Data

  init(
    host: String = Bundle.main.object(forInfoDictionaryKey: "AutomationHost") as? String ?? "",
    send: @escaping @MainActor (URLRequest) async throws -> Data = {
      try await Transport().data($0)
    }
  ) {
    self.host = host
    self.send = send
  }

  private func fetch<Value: Decodable>(_ request: URLRequest) async throws -> Value {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return try decoder.decode(Value.self, from: await send(request))
  }
  private let teamHost = Bundle.main.object(forInfoDictionaryKey: "AccessHost") as? String ?? ""
  private var resource: String { "https://" + host }
  private var bearer: String?

  struct Metadata: Decodable {
    let authorizationEndpoint: URL
    let tokenEndpoint: URL
    let registrationEndpoint: URL
  }

  struct Client: Decodable { let clientId: String }
  struct Token: Decodable { let accessToken: String }

  private func discover() async throws -> Metadata {
    guard host != "example.invalid", !host.isEmpty,
      let url = URL(string: resource + "/.well-known/oauth-authorization-server"),
      url.host == host
    else { throw Failure.configuration }
    let info: Metadata = try await fetch(URLRequest(url: url))
    for endpoint in [info.authorizationEndpoint, info.tokenEndpoint, info.registrationEndpoint] {
      guard endpoint.scheme == "https", let domain = endpoint.host,
        domain == host || domain == teamHost, endpoint.port == nil,
        endpoint.user == nil, endpoint.password == nil
      else { throw Failure.configuration }
    }
    return info
  }

  private func register(_ info: Metadata) async throws -> String {
    let key = "publicClient." + resource
    if let existing = UserDefaults.standard.string(forKey: key) { return existing }
    var request = URLRequest(url: info.registrationEndpoint)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try JSONSerialization.data(withJSONObject: [
      "client_name": "Bonsai",
      "redirect_uris": [Self.callback],
      "token_endpoint_auth_method": "none",
      "grant_types": ["authorization_code"],
      "response_types": ["code"],
    ])
    let client: Client = try await fetch(request)
    UserDefaults.standard.set(client.clientId, forKey: key)
    return client.clientId
  }

  static func callbackCode(_ url: URL, state: String) throws -> String {
    guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
      parts.scheme == scheme, parts.host == nil, parts.fragment == nil,
      parts.path == "/oauth/callback", let items = parts.queryItems,
      items.filter({ $0.name == "state" }).map(\.value) == [state],
      !items.contains(where: { $0.name == "error" }),
      items.count(where: { $0.name == "code" }) == 1,
      let code = items.first(where: { $0.name == "code" })?.value, !code.isEmpty
    else { throw Failure.callback }
    return code
  }

  func authenticate(_ browser: WebAuthenticationSession) async throws {
    try await authorize { url in
      try await browser.authenticate(
        using: url, callback: .customScheme(Self.scheme), additionalHeaderFields: [:])
    }
  }

  func authorize(open: @MainActor (URL) async throws -> URL) async throws {
    let info = try await discover()
    let client = try await register(info)
    let state = UUID().uuidString
    let verifier = UUID().uuidString + UUID().uuidString
    let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64EncodedString()
      .replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
    let common = [
      URLQueryItem(name: "client_id", value: client),
      URLQueryItem(name: "redirect_uri", value: Self.callback),
      URLQueryItem(name: "resource", value: resource),
    ]
    let authorize = info.authorizationEndpoint.appending(
      queryItems: common + [
        URLQueryItem(name: "response_type", value: "code"),
        URLQueryItem(name: "state", value: state),
        URLQueryItem(name: "code_challenge_method", value: "S256"),
        URLQueryItem(name: "code_challenge", value: challenge),
      ])
    let result = try await open(authorize)
    let code = try Self.callbackCode(result, state: state)
    var form = URLComponents()
    form.queryItems =
      common + [
        URLQueryItem(name: "grant_type", value: "authorization_code"),
        URLQueryItem(name: "code_verifier", value: verifier),
        URLQueryItem(name: "code", value: code),
      ]
    var exchange = URLRequest(url: info.tokenEndpoint)
    exchange.httpMethod = "POST"
    exchange.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    exchange.httpBody = form.percentEncodedQuery?.replacing("+", with: "%2B").data(using: .utf8)
    let token: Token = try await fetch(exchange)
    bearer = token.accessToken
  }

  func inventory() async throws -> Inventory {
    try await ownerRead("/data")
  }

  func reports() async throws -> [RunRecord] { try await ownerRead("/audit") }

  func prompt(_ key: String) async throws -> String {
    struct Instructions: Decodable { let prompt: String }
    guard key.wholeMatch(of: /[a-f0-9]{64}/) != nil else { throw Failure.unavailable }
    let result: Instructions = try await ownerRead("/prompt/" + key)
    return result.prompt
  }

  private func ownerRead<Value: Decodable>(_ path: String) async throws -> Value {
    guard let bearer, let url = URL(string: resource + path) else { throw Failure.access }
    var request = URLRequest(url: url)
    request.setValue("Bearer " + bearer, forHTTPHeaderField: "Authorization")
    return try await fetch(request)
  }

  func disconnect() { bearer = nil }

  #if DEBUG && targetEnvironment(simulator)
    static func recoveryFixture() -> AccessClient {
      let client = AccessClient(host: "recovery.example.invalid", send: SimulatorSource.recovery())
      client.bearer = "fixture"
      return client
    }
  #endif
}
