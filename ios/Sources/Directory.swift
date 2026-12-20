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
          VStack(alignment: .leading, spacing: 3) {
            Text(
              "\(inventory.tasks.count) automations · \(groups.count) \(byType ? "types" : "projects")"
            )
            if let message = store.message {
              Text(message).foregroundStyle(.primary)
            } else if store.loading {
              Text("Refreshing…")
            } else if let time = store.updatedAt {
              Text("Updated \(time, format: .dateTime.hour().minute().second())")
            }
          }
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("inventory.status")
        } footer: {
          Text(inventory.label)
        }
      }
      .navigationTitle(byType ? "Types" : "Projects")
      .navigationDestination(for: String.self) { name in
        AutomationList(title: name, tasks: groups[name] ?? [], byType: byType)
      }
      .refreshable { await store.load() }
      .searchable(
        text: $query, placement: .navigationBarDrawer(displayMode: .always),
        prompt: byType ? "Find a type" : "Find a project"
      )
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button("Refresh", systemImage: "arrow.clockwise") {
            Task { await store.load() }
          }
          .disabled(store.loading)
        }
        ToolbarItem(placement: .topBarTrailing) {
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
  }

  private func names(_ groups: [String: [Automation]]) -> [String] {
    groups.keys.filter { query.isEmpty || $0.localizedStandardContains(query) }
      .sorted { lhs, rhs in
        let leftCount = groups[lhs]?.count(where: { !$0.nextRun.isEmpty }) ?? 0
        let rightCount = groups[rhs]?.count(where: { !$0.nextRun.isEmpty }) ?? 0
        if leftCount == rightCount { return lhs.localizedStandardCompare(rhs) == .orderedAscending }
        return leftCount > rightCount
      }
  }
}
