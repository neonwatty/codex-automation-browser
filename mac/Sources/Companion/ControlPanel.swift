import ServiceManagement
import SwiftUI

struct ControlPanel: View {
  @Bindable var model: CompanionModel
  @AppStorage("autoStart") private var autoStart = false
  @Environment(\.openURL) private var openURL

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label("Bonsai", systemImage: model.symbol).font(.title3.bold())
        Spacer()
        Text(model.state.rawValue).foregroundStyle(.secondary)
      }
      if let address = model.address {
        LabeledContent("Local only", value: address.absoluteString)
          .monospacedDigit().textSelection(.enabled)
      }
      if let time = model.lastRead, let counts = model.counts {
        LabeledContent("Last read · \(counts.total) automations") {
          Text(time, format: .dateTime.month().day().hour().minute().second())
        }
        Text(
          "\(counts.scheduled) scheduled · \(counts.paused) paused · \(counts.missing) without a next run"
        )
        .font(.callout).foregroundStyle(.secondary)
      }
      if let problem = model.problem {
        Label(problem, systemImage: "exclamationmark.triangle")
          .foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
      }
      HStack {
        if model.state == .stopped {
          Button("Start local service", systemImage: "play.fill", action: model.start)
            .buttonStyle(.borderedProminent)
        } else {
          Button("Open browser", systemImage: "safari") {
            if let address = model.address { openURL(address) }
          }
          .buttonStyle(.borderedProminent)
          Button("Refresh", systemImage: "arrow.clockwise", action: model.refresh)
            .disabled(model.refreshing)
          Spacer()
          Button("Stop", action: model.stop)
        }
      }
      .disabled(model.state == .starting || model.state == .stopping)
      Divider()
      DisclosureGroup("Local settings") {
        VStack(alignment: .leading, spacing: 8) {
          Text("Stop the service to edit. Starting saves these settings.")
            .font(.caption).foregroundStyle(.secondary)
          Grid(alignment: .leading) {
            GridRow {
              Text("Port")
              TextField("Automatic", text: $model.port).accessibilityLabel("Port")
            }
            GridRow {
              Text("Time zone")
              TextField("System", text: $model.zone).accessibilityLabel("Time zone")
            }
            GridRow {
              Text("Labels")
              TextField("Optional file path", text: $model.labelsPath).accessibilityLabel(
                "Labels file")
            }
          }
          .disabled(model.state != .stopped)
          Toggle("Start service when Bonsai opens", isOn: $autoStart)
          Button(
            model.login == .enabled || model.login == .requiresApproval
              ? "Disable launch at login" : "Enable launch at login", action: model.toggleLogin)
          if model.login == .requiresApproval {
            Button("Review Login Items", action: SMAppService.openSystemSettingsLoginItems)
          }
          if model.loginError { Text("Check Login Items in System Settings.") }
        }.padding(.top, 6)
      }
      HStack {
        Text("Tunnel unmanaged · Never forward this port")
          .font(.caption).foregroundStyle(.secondary)
        Spacer()
        Button("Quit") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
      }
    }
    .onAppear(perform: model.updateLoginStatus)
    .padding(16)
    .frame(width: 376)
  }
}
