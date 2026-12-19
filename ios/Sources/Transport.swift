import Foundation

final class Transport: NSObject, URLSessionTaskDelegate {
  enum Failure: Error {
    case configuration, access, unavailable, callback
  }

  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest
  ) async -> URLRequest? { nil }

  func data(_ request: URLRequest) async throws -> Data {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.httpCookieStorage = nil
    configuration.urlCache = nil
    configuration.timeoutIntervalForRequest = 18
    let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    defer { session.finishTasksAndInvalidate() }
    let (body, response) = try await session.data(for: request)
    guard let http = response as? HTTPURLResponse else { throw Failure.unavailable }
    switch http.statusCode {
    case 200, 201: break
    case 300..<400, 401, 403: throw Failure.access
    default: throw Failure.unavailable
    }
    return body
  }
}
