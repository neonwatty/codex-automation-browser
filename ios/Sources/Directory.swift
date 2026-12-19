import SwiftUI

struct Directory: View {
  @Environment(BrowserStore.self) private var store
  @State private var query = ""
  let inventory: Inventory
  let byType: Bool

  var body: some View {
    let groups = inventory.groups(byType: byType)
    NavigationStack {
      List {
        Section {
          ForEach(names(groups), id: \.self) { name in
            NavigationLink(value: name) {
              GroupRow(name: name, tasks: groups[name] ?? [], byType: byType)
            }
          }
        } header: {
          Text(
            "\(inventory.tasks.count) automations · \(groups.count) \(byType ? "types" : "projects")"
          )
        } footer: {
          Text(store.message ?? inventory.label)
        }
      }
      .navigationTitle(byType ? "Types" : "Projects")
      .navigationDestination(for: String.self) { name in
        AutomationList(title: name, tasks: groups[name] ?? [], byType: byType)
      }
      .searchable(text: $query, prompt: byType ? "Find a type" : "Find a project")
      .refreshable { await store.load() }
      .toolbar {
        if store.local {
          Text("Local").foregroundStyle(.secondary)
        } else {
          Button(
            "Disconnect", systemImage: "rectangle.portrait.and.arrow.right", action: store.signOut
          )
          .disabled(store.loading)
        }
      }
    }
  }

  private func names(_ groups: [String: [Automation]]) -> [String] {
    groups.keys.filter { query.isEmpty || $0.localizedStandardContains(query) }
      .sorted { lhs, rhs in
        let a = groups[lhs]?.count(where: { !$0.nextRun.isEmpty }) ?? 0
        let b = groups[rhs]?.count(where: { !$0.nextRun.isEmpty }) ?? 0
        return a == b ? lhs.localizedStandardCompare(rhs) == .orderedAscending : a > b
      }
  }
}
