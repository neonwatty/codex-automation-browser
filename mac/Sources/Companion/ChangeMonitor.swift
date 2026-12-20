import Foundation

/// Watch the directory too, so a newly created or replaced WAL is picked up.
@MainActor
final class ChangeMonitor {
  private let directory: URL
  private let refresh: @MainActor () -> Void
  private var sources = [DispatchSourceFileSystemObject]()
  private var pending: Task<Void, Never>?
  private var stopped = false

  init(home: URL, refresh: @escaping @MainActor () -> Void) {
    directory = home.appending(path: "sqlite")
    self.refresh = refresh
    ensureWatching()
  }

  func ensureWatching() {
    guard !stopped, sources.isEmpty else { return }
    if !observe(directory) {
      observe(directory.deletingLastPathComponent())
      // The directory may have appeared while the parent watch was being installed.
      guard observe(directory) else { return }
    }
    observe(directory.appending(path: "codex.db"))
    observe(directory.appending(path: "codex.db-wal"))
  }

  @discardableResult
  private func observe(_ url: URL) -> Bool {
    let descriptor = open(url.path, O_EVTONLY)
    guard descriptor >= 0 else { return false }
    let source = DispatchSource.makeFileSystemObjectSource(
      fileDescriptor: descriptor, eventMask: [.write, .rename, .delete], queue: .main)
    source.setEventHandler { [weak self] in
      Task { @MainActor in self?.changed() }
    }
    source.setCancelHandler { close(descriptor) }
    sources.append(source)
    source.resume()
    return true
  }

  private func changed() {
    guard !stopped, pending == nil else { return }
    pending = Task {
      do { try await Task.sleep(for: .seconds(1)) } catch { return }
      for source in sources { source.cancel() }
      sources.removeAll()
      ensureWatching()
      refresh()
      pending = nil
    }
  }

  func stop() {
    stopped = true
    pending?.cancel()
    for source in sources { source.cancel() }
    sources.removeAll()
  }
}
