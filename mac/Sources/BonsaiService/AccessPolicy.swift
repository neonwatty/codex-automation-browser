import Foundation
import Security

/// An explicit issuer-backed policy or offline public pins, never a fallback between them.
struct AccessPolicy: Sendable {
  private struct Settings: Decodable {
    let host, issuer, audience, owner: String
    let publicKeys: [String: Data]?
    let keySource: String?
  }

  private let settings: Settings
  let automatic: SigningKeys?

  private enum Failure: Error { case invalidPolicy }

  init(file: URL, fetch: @escaping SigningKeys.Fetch = AccessCertificates.fetch) throws {
    let input = try JSONDecoder().decode(Settings.self, from: Data(contentsOf: file))
    guard input.host.wholeMatch(of: /[a-zA-Z0-9.-]+/) != nil,
      input.issuer.wholeMatch(of: /https:\/\/[a-zA-Z0-9-]+\.cloudflareaccess\.com/) != nil,
      [input.audience, input.owner].allSatisfy({
        !$0.isEmpty && !$0.contains(where: { $0.isWhitespace })
      })
    else { throw Failure.invalidPolicy }
    if input.keySource == "cloudflare" {
      guard input.publicKeys == nil, let url = URL(string: input.issuer + "/cdn-cgi/access/certs")
      else { throw Failure.invalidPolicy }
      automatic = SigningKeys(url: url, fetch: fetch)
    } else {
      guard input.keySource == nil, let pins = input.publicKeys, !pins.isEmpty,
        pins.values.allSatisfy({ Self.key($0) != nil }),
        pins.keys.allSatisfy({ !$0.isEmpty && !$0.contains(where: { $0.isWhitespace }) })
      else { throw Failure.invalidPolicy }
      automatic = nil
    }
    settings = input
  }

  static func key(_ data: Data) -> SecKey? {
    let attributes =
      [
        kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPublic,
      ] as CFDictionary
    guard let key = SecKeyCreateWithData(data as CFData, attributes, nil),
      SecKeyGetBlockSize(key) >= 256
    else { return nil }
    return key
  }

  private struct Header: Decodable {
    let alg, kid: String
  }

  private struct Claims: Decodable {
    let iss, email: String
    let aud: [String]
    let exp: Int64
    let nbf, iat: Int64?
  }

  private func publicKey(_ id: String) async -> Data? {
    if let automatic { return await automatic.key(id) }
    return settings.publicKeys?[id]
  }

  func accepts(host requestedHost: String?, assertion: String?) async -> Bool {
    guard requestedHost == settings.host, let assertion else { return false }
    let parts = assertion.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3, let headerData = Self.decode(parts[0]),
      let header = try? JSONDecoder().decode(Header.self, from: headerData),
      header.alg == "RS256", !header.kid.isEmpty, let data = await publicKey(header.kid),
      let key = Self.key(data),
      let signature = Self.decode(parts[2]),
      SecKeyVerifySignature(
        key, .rsaSignatureMessagePKCS1v15SHA256,
        Data(parts.prefix(2).joined(separator: ".").utf8) as CFData, signature as CFData, nil),
      let payload = Self.decode(parts[1]),
      let claims = try? JSONDecoder().decode(Claims.self, from: payload)
    else { return false }
    let seconds = Int64(Date.now.timeIntervalSince1970)
    return claims.iss == settings.issuer && claims.aud.contains(settings.audience)
      && claims.email == settings.owner
      && claims.exp > seconds && (claims.nbf ?? 0) <= seconds && (claims.iat ?? 0) <= seconds
  }

  static func decode(_ part: Substring) -> Data? {
    guard part.wholeMatch(of: /[a-zA-Z0-9_-]+/) != nil else { return nil }
    let text = part.replacingOccurrences(of: "-", with: "+").replacingOccurrences(
      of: "_", with: "/")
    return Data(base64Encoded: text + String(repeating: "=", count: (4 - text.count % 4) % 4))
  }
}
