import Foundation
import Hummingbird

public struct Server: HTTPResponder {
  public typealias Context = BasicRequestContext
  private let reader: InventorySource
  private let html: String
  private let script, style: Data
  private let access: AccessPolicy?
  private let diagnostics: RequestDiagnostics?
  private let binding = Binding()

  private actor Binding {
    var authority: String?
    func set(port: Int) { authority = "127.0.0.1:\(port)" }
  }

  public init(
    reader: InventorySource, web: URL, accessFile: URL? = nil,
    diagnostics: RequestDiagnostics? = nil
  ) throws {
    self.diagnostics = accessFile == nil ? nil : diagnostics
    self.reader = reader
    html = try String(contentsOf: web.appending(path: "index.html"), encoding: .utf8)
    script = try Data(contentsOf: web.appending(path: "app.js"))
    style = try Data(contentsOf: web.appending(path: "styles.css"))
    access = try accessFile.map { try AccessPolicy(file: $0) }
  }

  public func run(port: Int = 0, ready: @Sendable @escaping (Int) async -> Void) async throws {
    guard port == 0 || (49152...65535).contains(port) else { throw Failure.port }
    let refresh = try await access?.automatic?.start()
    defer { refresh?.cancel() }
    var app = Application(
      responder: self, configuration: .init(address: .hostname("127.0.0.1", port: port)),
      onServerRunning: { channel in
        guard let actual = channel.localAddress?.port else { return }
        await binding.set(port: actual)
        await ready(actual)
      })
    app.logger.logLevel = .critical
    if access != nil {
      try await app.runService(gracefulShutdownSignals: [.sigterm, .sigint])
    } else {
      try await app.run()
    }
  }

  enum Failure: Error { case port }

  private func authorized(_ request: Request) async -> Bool {
    let host = request.head.authority
    if let access {
      return await access.accepts(
        host: host, assertion: request.headers[.init("Cf-Access-Jwt-Assertion")!])
    }
    guard let actual = await binding.authority, host == actual,
      request.headers[.init("Sec-Fetch-Site")!] != "cross-site"
    else { return false }
    return [
      "Forwarded", "X-Forwarded-For", "X-Forwarded-Host", "CF-Connecting-IP",
      "Cf-Access-Jwt-Assertion",
    ].allSatisfy { request.headers[.init($0)!] == nil }
  }

  private func ownerData(_ path: String) async throws -> Data? {
    if path == "/audit" { return try await reader.reports() }
    let key = String(path.dropFirst("/prompt/".count))
    guard key.wholeMatch(of: /[a-f0-9]{64}/) != nil else { return nil }
    return try await reader.instructions(key: key)
  }

  public func respond(to request: Request, context _: Context) async throws -> Response {
    let start = Date()
    let clock = ContinuousClock.now
    let policy =
      "default-src 'none'; base-uri 'none'; object-src 'none'; frame-ancestors 'none'; "
      + "script-src 'self'; connect-src 'self'; style-src 'self' 'unsafe-inline'; "
      + "img-src 'self' data:; form-action 'self'"
    func reply(
      _ status: HTTPResponse.Status, _ data: Data, _ type: String = "text/plain"
    ) -> Response {
      let headers: HTTPFields = [
        .contentType: type + "; charset=utf-8", .cacheControl: "private, no-store",
        .init("X-Content-Type-Options")!: "nosniff", .init("Referrer-Policy")!: "no-referrer",
        .init("Cross-Origin-Resource-Policy")!: "same-origin",
        .init("Content-Security-Policy")!: policy,
      ]
      let response = Response(
        status: status, headers: headers, body: .init(byteBuffer: .init(bytes: data)))
      return request.method == .head ? response.createHeadResponse() : response
    }
    guard await authorized(request) else { return reply(.forbidden, Data("Forbidden".utf8)) }
    let path = request.uri.path
    // The loopback preview has no owner identity and must never expose these reads.
    if access != nil, request.method == .get, path == "/audit" || path.hasPrefix("/prompt/") {
      do {
        guard let data = try await ownerData(path) else { return reply(.notFound, Data()) }
        return reply(.ok, data, "application/json")
      } catch {
        return reply(.serviceUnavailable, Data())
      }
    }
    guard request.method == .get || request.method == .head,
      ["/", "/data", "/app.js", "/styles.css"].contains(path)
    else { return reply(.notFound, Data("Not found".utf8)) }
    if path == "/app.js" { return reply(.ok, script, "text/javascript") }
    if path == "/styles.css" { return reply(.ok, style, "text/css") }
    func inventoryReply(
      _ status: HTTPResponse.Status, _ data: Data, _ type: String = "text/plain"
    ) -> Response {
      diagnostics?.record(
        start: start, elapsed: clock.duration(to: .now), status: status.code,
        headers: request.headers)
      return reply(status, data, type)
    }
    do {
      let data = try await reader.json()
      if path == "/data" { return inventoryReply(.ok, data, "application/json") }
      guard let json = String(data: data, encoding: .utf8) else {
        return inventoryReply(.internalServerError, Data())
      }
      let snapshot = json.replacingOccurrences(
        of: "<", with: "\\u003c")
      let page = html.replacingOccurrences(of: "SNAPSHOT_DATA", with: snapshot)
      return inventoryReply(.ok, Data(page.utf8), "text/html")
    } catch {
      let message =
        "Cannot read local Codex data. Check CODEX_HOME, database access and schema, then reload."
      return inventoryReply(.serviceUnavailable, Data(message.utf8))
    }
  }
}
