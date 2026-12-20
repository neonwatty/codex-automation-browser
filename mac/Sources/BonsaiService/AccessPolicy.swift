import Foundation
import Security

/// Private, operator-provisioned pins. No network discovery or implicit local fallback.
struct AccessPolicy: Decodable, Sendable {
  let host: String
  let issuer: String
  let audience: String
  let owner: String
  let publicKeys: [String: Data]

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
    guard requestedHost == host, host.wholeMatch(of: /[a-zA-Z0-9.-]+/) != nil,
      issuer.wholeMatch(of: /https:\/\/[a-zA-Z0-9-]+\.cloudflareaccess\.com/) != nil,
      !audience.isEmpty, !owner.isEmpty, let assertion
    else { return false }
    let parts = assertion.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3, let headerData = decode(parts[0]),
      let header = try? JSONDecoder().decode(Header.self, from: headerData),
      header.alg == "RS256", !header.kid.isEmpty, let key = publicKeys[header.kid],
      let signature = decode(parts[2]),
      verify(signature, message: Data(parts.prefix(2).joined(separator: ".").utf8), key: key),
      let payload = decode(parts[1]),
      let claims = try? JSONDecoder().decode(Claims.self, from: payload)
    else { return false }
    let seconds = Int64(now.timeIntervalSince1970)
    return claims.iss == issuer && claims.aud.contains(audience) && claims.email == owner
      && claims.exp > seconds && (claims.nbf ?? 0) <= seconds && (claims.iat ?? 0) <= seconds
  }

  private func decode(_ part: Substring) -> Data? {
    guard part.wholeMatch(of: /[a-zA-Z0-9_-]+/) != nil else { return nil }
    let text = part.replacingOccurrences(of: "-", with: "+").replacingOccurrences(
      of: "_", with: "/")
    return Data(base64Encoded: text + String(repeating: "=", count: (4 - text.count % 4) % 4))
  }

  private func verify(_ signature: Data, message: Data, key: Data) -> Bool {
    let attributes =
      [
        kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPublic,
      ] as CFDictionary
    guard let rsa = SecKeyCreateWithData(key as CFData, attributes, nil),
      SecKeyGetBlockSize(rsa) >= 256
    else { return false }
    return SecKeyVerifySignature(
      rsa, .rsaSignatureMessagePKCS1v15SHA256, message as CFData, signature as CFData, nil)
  }
}
