import Darwin
import Foundation

/// Send only the local process ID and outcome of an authenticated inventory read.
/// The operator binds a temporary datagram socket during a readiness check.
struct ReadHealth: Sendable {
  private let path: String

  init(_ file: URL) throws {
    path = file.path
    guard path.utf8.count < MemoryLayout.size(ofValue: sockaddr_un().sun_path),
      !path.utf8.contains(0)
    else { throw Invalid.input }
  }

  func report(success: Bool) {
    let descriptor = socket(AF_UNIX, SOCK_DGRAM, 0)
    guard descriptor >= 0 else { return }
    defer { close(descriptor) }
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
    withUnsafeMutableBytes(of: &address.sun_path) { buffer in
      buffer.copyBytes(from: path.utf8CString.map { UInt8(bitPattern: $0) })
    }
    let size = socklen_t(address.sun_len)
    let message = "\(getpid()) \(success ? 1 : 0)"
    withUnsafePointer(to: &address) { pointer in
      pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { target in
        message.withCString { bytes in
          _ = sendto(descriptor, bytes, message.utf8.count, MSG_DONTWAIT, target, size)
        }
      }
    }
  }
}
