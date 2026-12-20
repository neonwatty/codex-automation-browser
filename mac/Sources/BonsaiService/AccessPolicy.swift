import Foundation
import Security

/// Private, operator-provisioned pins. No network discovery or implicit local fallback.
struct AccessPolicy: Sendable {
  private struct Settings: Decodable {
    let host, issuer, audience, owner: String
    let publicKeys: [String: Data]
  }

  private let settings: Settings

  private enum Failure: Error { case invalidPolicy }

  init(file: URL) throws {
    let input = try JSONDecoder().decode(Settings.self, from: Data(contentsOf: file))
    guard input.host.wholeMatch(of: /[a-zA-Z0-9.-]+/) != nil,
      input.issuer.wholeMatch(of: /https:\/\/[a-zA-Z0-9-]+\.cloudflareaccess\.com/) != nil,
      !input.publicKeys.isEmpty, input.publicKeys.values.allSatisfy({ Self.key($0) != nil }),
      ([input.audience, input.owner] + input.publicKeys.keys).allSatisfy({
        !$0.isEmpty && !$0.contains(where: { $0.isWhitespace })
      })
    else { throw Failure.invalidPolicy }
    settings = input
  }

  private static func key(_ data: Data) -> SecKey? {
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

  func accepts(host requestedHost: String?, assertion: String?, now: Date = .now) -> Bool {
    guard requestedHost == settings.host, let assertion else { return false }
    let parts = assertion.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3, let headerData = decode(parts[0]),
      let header = try? JSONDecoder().decode(Header.self, from: headerData),
      header.alg == "RS256", !header.kid.isEmpty, let data = settings.publicKeys[header.kid],
      let key = Self.key(data),
      let signature = decode(parts[2]),
      SecKeyVerifySignature(
        key, .rsaSignatureMessagePKCS1v15SHA256,
        Data(parts.prefix(2).joined(separator: ".").utf8) as CFData, signature as CFData, nil),
      let payload = decode(parts[1]),
      let claims = try? JSONDecoder().decode(Claims.self, from: payload)
    else { return false }
    let seconds = Int64(now.timeIntervalSince1970)
    return claims.iss == settings.issuer && claims.aud.contains(settings.audience)
      && claims.email == settings.owner
      && claims.exp > seconds && (claims.nbf ?? 0) <= seconds && (claims.iat ?? 0) <= seconds
  }

  private func decode(_ part: Substring) -> Data? {
    guard part.wholeMatch(of: /[a-zA-Z0-9_-]+/) != nil else { return nil }
    let text = part.replacingOccurrences(of: "-", with: "+").replacingOccurrences(
      of: "_", with: "/")
    return Data(base64Encoded: text + String(repeating: "=", count: (4 - text.count % 4) % 4))
  }
}
