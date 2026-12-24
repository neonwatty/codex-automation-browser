import SwiftUI

@main
struct BrowserApp: App {
  @State private var store = BrowserStore()

  var body: some Scene {
    WindowGroup {
      Group {
        if let inventory = store.inventory {
          TabView {
            Tab("Projects", systemImage: "folder") {
              Directory(inventory: inventory, byType: false)
            }
            Tab("Types", systemImage: "square.stack.3d.up") {
              Directory(inventory: inventory, byType: true)
            }
            if store.showsReports {
              Tab("Runs", systemImage: "tray") {
                RunInbox(mailbox: $store.mailbox)
              }.badge(store.mailbox.badge)
            }
          }
        } else {
          ConnectionView()
        }
      }
      .tint(.teal)
      .environment(store)
      .task {
        #if DEBUG && targetEnvironment(simulator)
          if let read = SimulatorSource.reader(arguments: ProcessInfo.processInfo.arguments) {
            store.simulatorRead = read
            await store.load()
          }
        #endif
      }
    }
  }
}
