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
    var ids = Set<String>()
    for entry in document.keys {
      guard entry.alg == "RS256", entry.kty == "RSA", entry.use == "sig",
        !entry.kid.isEmpty, entry.kid.utf8.count <= 128,
        !entry.kid.contains(where: { $0.isWhitespace }), ids.insert(entry.kid).inserted
      else { throw Failure.unavailable }
    }
    var keys = [String: Data]()
    for item in document.certificates {
      let lines = item.cert.split(whereSeparator: { $0.isNewline })
      guard ids.remove(item.kid) != nil,
        lines.first == "-----BEGIN CERTIFICATE-----", lines.last == "-----END CERTIFICATE-----",
        let der = Data(base64Encoded: lines.dropFirst().dropLast().joined()),
        let certificate = SecCertificateCreateWithData(nil, der as CFData),
        let key = SecCertificateCopyKey(certificate),
        SecKeyIsAlgorithmSupported(key, .verify, .rsaSignatureMessagePKCS1v15SHA256),
        let bytes = SecKeyCopyExternalRepresentation(key, nil) as Data?,
        AccessPolicy.key(bytes) != nil
      else { throw Failure.unavailable }
      keys[item.kid] = bytes
    }
    return keys
  }
}

private struct Document: Decodable {
  struct Entry: Decodable {
    let kid, alg, use, kty: String
  }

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
