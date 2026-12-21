import Foundation
import Testing
import os

@testable import BonsaiService

private let issuer = "https://example.cloudflareaccess.com"
private let endpoint = URL(string: issuer + "/cdn-cgi/access/certs")!

private actor Publisher {
  var requests = 0
  var response: Data?

  func publish(_ data: Data?) { response = data }

  func fetch(_ url: URL) async throws -> Data {
    #expect(url == endpoint)
    requests += 1
    await Task.yield()
    guard let response else { throw URLError(.timedOut) }
    return response
  }
}

private struct Signer {
  let id: String
  let modulus: String
  let certificate: String
  let directory: URL

  init(_ id: String, in directory: URL) throws {
    self.id = id
    self.directory = directory
    let result = try Self.openssl(
      directory,
      [
        "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", id,
        "-subj", "/CN=example.invalid", "-days", "1",
      ])
    let output = try Self.openssl(directory, ["rsa", "-in", id, "-modulus", "-noout"])
    let hex = try #require(String(bytes: output, encoding: .utf8)).trimmingCharacters(
      in: .whitespacesAndNewlines)
    var digits = hex.dropFirst("Modulus=".count)
    var bytes = Data()
    while !digits.isEmpty {
      bytes.append(try #require(UInt8(digits.prefix(2), radix: 16)))
      digits = digits.dropFirst(2)
    }
    modulus = bytes.base64EncodedString().replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    certificate = try #require(String(bytes: result, encoding: .utf8))
  }

  private static func openssl(_ directory: URL, _ arguments: [String]) throws -> Data {
    let tool = Process()
    tool.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
    tool.arguments = arguments
    tool.currentDirectoryURL = directory
    tool.standardError = FileHandle.nullDevice
    tool.standardInput = FileHandle.nullDevice
    let output = Pipe()
    tool.standardOutput = output
    try tool.run()
    let result = output.fileHandleForReading.readDataToEndOfFile()
    tool.waitUntilExit()
    try #require(tool.terminationStatus == 0)
    return result
  }

  func token() throws -> String {
    func encode(_ data: Data) -> String {
      data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
    let header = try JSONSerialization.data(withJSONObject: ["kid": id, "alg": "RS256"])
    let claims: [String: Any] = [
      "iss": issuer, "email": "owner@example.invalid", "aud": ["app"],
      "exp": Int(Date.now.timeIntervalSince1970) + 120,
    ]
    let message = encode(header) + "." + encode(try JSONSerialization.data(withJSONObject: claims))
    try Data(message.utf8).write(to: directory.appending(path: "message"))
    let signature = try Self.openssl(directory, ["dgst", "-sha256", "-sign", id, "message"])
    return message + "." + encode(signature)
  }
}

private func document(
  _ signers: [Signer], algorithm: String = "RS256", override: Signer? = nil
) throws -> Data {
  try JSONSerialization.data(withJSONObject: [
    "keys": signers.map {
      ["kid": $0.id, "alg": algorithm, "kty": "RSA", "use": "sig", "n": $0.modulus, "e": "AQAB"]
    },
    "public_certs": signers.map { ["kid": $0.id, "cert": (override ?? $0).certificate] },
  ])
}

private func scratch() throws -> URL {
  let path = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(
    at: path, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
  return path
}

@Test func signingKeyRotation() async throws {
  let home = try scratch()
  defer { try? FileManager.default.removeItem(at: home) }
  let old = try Signer("first", in: home)
  let next = try Signer("second", in: home)
  let mismatched = try document([old], override: next)
  #expect(throws: (any Error).self) { try AccessCertificates.parse(mismatched) }
  let invalid = try document([old, old])
  #expect(throws: (any Error).self) { try AccessCertificates.parse(invalid) }
  #expect(throws: (any Error).self) {
    try AccessCertificates.parse(document([old], algorithm: "other"))
  }
  let publisher = Publisher()
  let time = OSAllocatedUnfairLock(initialState: ContinuousClock.now)
  let cache = SigningKeys(url: endpoint, fetch: publisher.fetch, now: { time.withLock { $0 } })
  await publisher.publish(try document([old]))
  let loop = try await cache.start()
  defer { loop.cancel() }
  let before = await cache.key(old.id)
  #expect(before != nil)
  await publisher.publish(try document([old, next]))
  await withTaskGroup(of: Data?.self) { group in
    for _ in 0..<20 { group.addTask { await cache.key(next.id) } }
    for await key in group { #expect(key != nil && key != before) }
  }
  #expect(await publisher.requests == 2)
  #expect(await cache.key(old.id) == before)
  #expect(await cache.key("unknown") == nil)
  #expect(await publisher.requests == 2)
  await publisher.publish(try document([next]))
  time.withLock { $0 = $0.advanced(by: .seconds(6 * 3600)) }
  #expect(await cache.key(old.id) == nil)
  #expect(await publisher.requests == 3)
  await publisher.publish(mismatched)
  time.withLock { $0 = $0.advanced(by: .seconds(6 * 3600)) }
  #expect(await cache.key(next.id) != nil)
  #expect(await cache.key(old.id) == nil)
  await publisher.publish(nil)
  time.withLock { $0 = $0.advanced(by: .seconds(18 * 3600 - 1)) }
  #expect(await cache.key(next.id) != nil)
  time.withLock { $0 = $0.advanced(by: .seconds(1)) }
  #expect(await cache.key(next.id) == nil)
  await publisher.publish(try document([next]))
  time.withLock { $0 = $0.advanced(by: .seconds(60)) }
  #expect(await cache.key(next.id) != nil)
}

@Test func automaticPolicyValidatesSignatures() async throws {
  let home = try scratch()
  defer { try? FileManager.default.removeItem(at: home) }
  let signer = try Signer("first", in: home)
  let second = try Signer("second", in: home)
  let file = home.appending(path: "policy")
  let host = "inventory.example.invalid"
  let settings = [
    "issuer": issuer, "host": host, "keySource": "cloudflare", "owner": "owner@example.invalid",
    "audience": "app",
  ]
  try JSONEncoder().encode(settings).write(to: file)
  let publisher = Publisher()
  let unavailable = try AccessPolicy(file: file, fetch: publisher.fetch)
  let empty = try #require(unavailable.automatic)
  await #expect(throws: (any Error).self) { try await empty.start() }
  let access = try AccessPolicy(file: file, fetch: publisher.fetch)
  await publisher.publish(try document([signer]))
  let automatic = try #require(access.automatic)
  let loop = try await automatic.start()
  defer { loop.cancel() }
  let token = try signer.token()
  #expect(await access.accepts(host: host, assertion: token))
  #expect(await !access.accepts(host: "other", assertion: token))
  #expect(await !access.accepts(host: host, assertion: token + "x"))
  await publisher.publish(try document([second]))
  #expect(try await access.accepts(host: host, assertion: second.token()))
  #expect(await !access.accepts(host: host, assertion: token))
}
