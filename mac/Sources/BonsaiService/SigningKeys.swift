import Foundation
import os

/// One cache per configured origin. ContinuousClock includes time spent asleep.
actor SigningKeys {
  typealias Fetch = @Sendable (URL) async throws -> Data
  private let url: URL
  private let fetch: Fetch
  private let now: @Sendable () -> ContinuousClock.Instant
  private var keys = [String: Data]()
  private var success: ContinuousClock.Instant?
  private var retryAfter: ContinuousClock.Instant?
  private var unknownAfter: ContinuousClock.Instant?
  private var pending: Task<Void, Never>?
  private let log = Logger(subsystem: "Bonsai", category: "Access")

  init(
    url: URL, fetch: @escaping Fetch,
    now: @escaping @Sendable () -> ContinuousClock.Instant = { .now }
  ) {
    self.url = url
    self.fetch = fetch
    self.now = now
  }

  func start() async throws -> Task<Void, Never> {
    await refresh()
    guard usable else { throw AccessCertificates.Failure.unavailable }
    return Task {
      while !Task.isCancelled {
        do { try await Task.sleep(for: .seconds(60)) } catch { return }
        await refresh()
      }
    }
  }

  private var usable: Bool {
    guard let success else { return false }
    return success.duration(to: now()) < .seconds(24 * 3600)
  }

  func key(_ id: String) async -> Data? {
    await refresh(missing: keys[id] == nil)
    guard usable else { return nil }
    return keys[id]
  }

  private func refresh(missing: Bool = false) async {
    if let pending {
      await pending.value
      return
    }
    let instant = now()
    if let retryAfter, instant < retryAfter { return }
    if let success, success.duration(to: instant) < .seconds(6 * 3600) {
      guard missing else { return }
      if let unknownAfter, instant < unknownAfter { return }
    }
    if missing { unknownAfter = instant.advanced(by: .seconds(60)) }
    let task = Task { await update() }
    pending = task
    await task.value
  }

  private func update() async {
    defer { pending = nil }
    let started = now()
    do {
      let replacement = try AccessCertificates.parse(await fetch(url))
      guard started.duration(to: now()) < .seconds(60) else {
        throw AccessCertificates.Failure.unavailable
      }
      keys = replacement
      success = started
      if retryAfter != nil { log.notice("Access key refresh recovered") }
      retryAfter = nil
    } catch {
      retryAfter = now().advanced(by: .seconds(60))
      log.error("Access key refresh failed")
    }
  }
}
