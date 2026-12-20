import AppKit
import BonsaiKit
import BonsaiService
import Observation
import ServiceManagement

@Observable @MainActor
final class CompanionModel {
  enum State: String {
    case stopped = "Stopped"
    case starting = "Starting…"
    case running = "Running"
    case stopping = "Stopping…"
  }

  private(set) var state = State.stopped
  private(set) var lastRead: Date?
  private(set) var counts: StatusCounts?
  private(set) var problem: String?
  private(set) var address: URL?
  private(set) var refreshing = false
  private(set) var login = SMAppService.mainApp.status
  private(set) var loginError = false

  var port = UserDefaults.standard.string(forKey: "port") ?? ""
  var zone = UserDefaults.standard.string(forKey: "zone") ?? ""
  var labelsPath = UserDefaults.standard.string(forKey: "labels") ?? ""
  private var service: Task<Void, Never>?
  private var source: InventorySource?
  private var monitor: ChangeMonitor?
  private var generation = UUID()
  private var refreshPending = false

  var symbol: String {
    if problem != nil { return "exclamationmark.circle" }
    return state == .running ? "circle.hexagongrid.fill" : "circle.hexagongrid"
  }

  init() {
    if UserDefaults.standard.bool(forKey: "autoStart") { start(saveSettings: false) }
  }

  func start() { start(saveSettings: true) }

  private func start(saveSettings: Bool) {
    guard state == .stopped else { return }
    guard let number = Int(port.isEmpty ? "0" : port),
      number == 0 || (49152...65535).contains(number),
      zone.isEmpty || TimeZone(identifier: zone) != nil,
      labelsPath.isEmpty || labelsPath.hasPrefix("/")
    else {
      problem =
        "Use port 49152–65535, a valid time zone and an absolute labels path, or leave them blank."
      return
    }
    if saveSettings {
      let defaults = UserDefaults.standard
      defaults.set(port, forKey: "port")
      defaults.set(zone, forKey: "zone")
      defaults.set(labelsPath, forKey: "labels")
    }
    let reader = LocalReader(
      zone: zone.isEmpty ? TimeZone.current.identifier : zone,
      labelsFile: labelsPath.isEmpty ? nil : URL(fileURLWithPath: labelsPath))
    let token = UUID()
    generation = token
    let source = InventorySource(reader) { [weak self] value in
      Task { @MainActor in
        guard let self, self.generation == token, self.state == .running else { return }
        if let value {
          self.monitor?.ensureWatching()
          self.counts = value
          self.lastRead = .now
          self.problem = nil
        } else {
          self.problem = "Read failed. Check Codex home, database access and labels."
        }
      }
    }
    self.source = source
    state = .starting
    problem = nil
    counts = nil
    lastRead = nil
    service = Task { [self] in
      do {
        guard let web = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
        let server = try Server(reader: source, web: web)
        try await server.run(port: number) { [weak self] port in
          await self?.started(port, home: reader.home)
        }
      } catch {
        if !Task.isCancelled {
          problem = "Couldn’t start. Check the app bundle or try a different port."
        }
      }
      monitor?.stop()
      monitor = nil
      address = nil
      refreshing = false
      refreshPending = false
      state = .stopped
      self.source = nil
      service = nil
    }
  }

  private func started(_ port: Int, home: URL) {
    guard state == .starting else { return }
    address = URL(string: "http://127.0.0.1:\(port)")
    state = .running
    monitor = ChangeMonitor(home: home) { [weak self] in self?.refresh() }
    refresh()
  }

  func stop() {
    guard state == .running else { return }
    state = .stopping
    monitor?.stop()
    service?.cancel()
  }

  func refresh() {
    guard state == .running, let source else { return }
    if refreshing {
      refreshPending = true
      return
    }
    let token = generation
    refreshing = true
    Task {
      // InventorySource reports read errors to the menu. Coalesce events during a read.
      guard generation == token, state == .running else { return }
      repeat {
        refreshPending = false
        _ = try? await source.json()
        guard generation == token, state == .running else { return }
      } while refreshPending
      refreshing = false
    }
  }

  func updateLoginStatus() { login = SMAppService.mainApp.status }

  func toggleLogin() {
    loginError = false
    do {
      if login == .enabled || login == .requiresApproval {
        try SMAppService.mainApp.unregister()
      } else {
        try SMAppService.mainApp.register()
      }
    } catch {
      loginError = true
    }
    updateLoginStatus()
  }
}
