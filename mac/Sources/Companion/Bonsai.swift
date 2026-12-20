import SwiftUI

@main
struct Bonsai: App {
  @State private var model = CompanionModel()

  var body: some Scene {
    MenuBarExtra {
      ControlPanel(model: model)
    } label: {
      Label("Bonsai", systemImage: model.symbol)
    }
    .menuBarExtraStyle(.window)
  }
}
