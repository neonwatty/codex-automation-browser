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
    watch()
  }

  private func watch() {
    for url in [
      directory, directory.appending(path: "codex.db"), directory.appending(path: "codex.db-wal"),
    ] {
      let descriptor = open(url.path, O_EVTONLY)
      guard descriptor >= 0 else { continue }
      let source = DispatchSource.makeFileSystemObjectSource(
        fileDescriptor: descriptor, eventMask: [.write, .rename, .delete], queue: .main)
      source.setEventHandler { [weak self] in
        Task { @MainActor in self?.changed() }
      }
      source.setCancelHandler { close(descriptor) }
      sources.append(source)
      source.resume()
    }
  }

  private func changed() {
    guard !stopped, pending == nil else { return }
    pending = Task {
      do { try await Task.sleep(for: .seconds(1)) } catch { return }
      for source in sources { source.cancel() }
      sources.removeAll()
      watch()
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
