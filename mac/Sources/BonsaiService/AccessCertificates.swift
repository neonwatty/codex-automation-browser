import Foundation
import Security

/// Trust only the configured Access team over HTTPS. No cookies, shared cache or redirects.
enum AccessCertificates {
  enum Failure: Error { case unavailable }
  private static let limit = 128 * 1024

  private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(
      _: URLSession, task _: URLSessionTask,
      willPerformHTTPRedirection _: HTTPURLResponse, newRequest _: URLRequest,
      completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
      completionHandler(nil)
    }
  }

  static func fetch(_ url: URL) async throws -> Data {
    let config = URLSessionConfiguration.ephemeral
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    config.timeoutIntervalForRequest = 5
    config.timeoutIntervalForResource = 10
    let session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    defer { session.invalidateAndCancel() }
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData)
    request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
    let (bytes, response) = try await session.bytes(for: request)
    guard let http = response as? HTTPURLResponse, http.statusCode == 200,
      http.url == url, http.expectedContentLength <= limit
    else { throw Failure.unavailable }
    var body = Data()
    for try await byte in bytes {
      guard body.count < limit else { throw Failure.unavailable }
      body.append(byte)
    }
    return body
  }

  /// Match every signing ID to its published certificate. Replace the entire set or none.
  static func parse(_ data: Data) throws -> [String: Data] {
    let document = try JSONDecoder().decode(Document.self, from: data)
    guard (1...16).contains(document.keys.count),
      document.keys.count == document.certificates.count
    else { throw Failure.unavailable }
    var entries = [String: Entry]()
    for entry in document.keys {
      guard entry.alg == "RS256", entry.kty == "RSA", entry.use == "sig",
        !entry.kid.isEmpty, entry.kid.utf8.count <= 128,
        !entry.kid.contains(where: { $0.isWhitespace }), entries[entry.kid] == nil
      else { throw Failure.unavailable }
      entries[entry.kid] = entry
    }
    var keys = [String: Data]()
    for item in document.certificates {
      let lines = item.cert.split(whereSeparator: { $0.isNewline })
      guard let entry = entries.removeValue(forKey: item.kid),
        lines.first == "-----BEGIN CERTIFICATE-----", lines.last == "-----END CERTIFICATE-----",
        let der = Data(base64Encoded: lines.dropFirst().dropLast().joined()),
        let certificate = SecCertificateCreateWithData(nil, der as CFData),
        let key = SecCertificateCopyKey(certificate),
        SecKeyIsAlgorithmSupported(key, .verify, .rsaSignatureMessagePKCS1v15SHA256),
        let bytes = SecKeyCopyExternalRepresentation(key, nil) as Data?,
        AccessPolicy.key(bytes) != nil, entry.matches(bytes)
      else { throw Failure.unavailable }
      keys[item.kid] = bytes
    }
    return keys
  }
}

private struct Document: Decodable {
  struct Certificate: Decodable {
    let kid, cert: String
  }

  let keys: [Entry]
  let certificates: [Certificate]

  enum CodingKeys: String, CodingKey {
    case keys
    case certificates = "public_certs"
  }
}

private struct Entry: Decodable {
  let kid, alg, use, kty, modulusText, exponentText: String

  enum CodingKeys: String, CodingKey {
    case kid, alg, use, kty
    case modulusText = "n"
    case exponentText = "e"
  }

  /// Security exports RSA public keys as PKCS#1. Compare both unsigned JWK
  /// integers using that same canonical DER representation.
  func matches(_ certificateKey: Data) -> Bool {
    guard let modulus = integer(modulusText), let exponent = integer(exponentText) else {
      return false
    }
    return certificateKey == tagged(0x30, modulus + exponent)
  }

  private func integer(_ text: String) -> Data? {
    guard text.utf8.count <= 2048,
      let bytes = AccessPolicy.decode(text[...]), let first = bytes.first, first != 0
    else { return nil }
    return tagged(0x02, first >= 128 ? Data([0]) + bytes : bytes)
  }

  private func tagged(_ tag: UInt8, _ bytes: Data) -> Data {
    let size = bytes.count
    if size < 128 { return Data([tag, UInt8(size)]) + bytes }
    if size < 256 { return Data([tag, 0x81, UInt8(size)]) + bytes }
    return Data([tag, 0x82, UInt8(size >> 8), UInt8(size & 255)]) + bytes
  }
}
