import BonsaiKit
import SwiftUI

struct Directory: View {
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(BrowserStore.self) private var store
  @State private var query = ""
  @State private var filter: ScheduleState?
  @State private var showingFilter = false
  @FocusState private var searching: Bool
  let inventory: Inventory
  let byType: Bool

  var body: some View {
    let groups = inventory.groups(byType: byType, query: query, state: filter)
    let names = Inventory.names(in: groups, matching: "")
    NavigationStack {
      List {
        Section {
          header
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        #if DEBUG && targetEnvironment(simulator)
          if byType { CoverageLink() }
        #endif
        Section {
          if groups.isEmpty {
            ContentUnavailableView(
              "No automations", systemImage: "magnifyingglass",
              description: Text("Try another search or change the status filter."))
          }
          ForEach(names, id: \.self) { name in
            NavigationLink(value: name) {
              GroupRow(name: name, tasks: groups[name] ?? [], byType: byType)
            }
            .accessibilityIdentifier("group." + name)
          }
        } header: {
          summary(groups)
        } footer: {
          Text(inventory.label)
        }
      }
      .listSectionSpacing(18)
      .navigationTitle(byType ? "Types" : "Projects")
      .toolbar(.hidden, for: .navigationBar)
      .navigationDestination(for: String.self) { name in
        AutomationList(title: name, tasks: groups[name] ?? [], byType: byType, zone: inventory.zone)
      }
      .refreshable { await store.load() }
      .scrollDismissesKeyboard(.immediately)
      .sheet(isPresented: $showingFilter) {
        let results = inventory.groups(byType: byType, query: query)
        let keys = Set(results.values.joined().map(\.key))
        StatusFilter(tasks: inventory.tasks.filter { keys.contains($0.key) }, selection: $filter)
      }
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 14) {
      ViewThatFits(in: .horizontal) {
        HStack {
          heading.fixedSize()
          Spacer()
          controls
        }
        VStack(alignment: .leading) {
          heading
          controls
        }
      }
      HStack(spacing: 8) {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
        TextField(
          textSize.isAccessibilitySize ? "Search" : (byType ? "Search types" : "Search projects"),
          text: $query
        )
        .accessibilityLabel(
          byType ? "Search types and automations" : "Search projects and automations"
        )
        .foregroundStyle(.primary)
        .focused($searching)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .submitLabel(.search)
        .accessibilityIdentifier("directory.search")
        if !query.isEmpty {
          Button("Clear search", systemImage: "xmark.circle.fill") { query = "" }
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
        }
      }
      .buttonStyle(.plain)
      .padding(.horizontal, 12)
      .frame(minHeight: 44)
      .background(.fill.tertiary, in: .rect(cornerRadius: 14))
      if let filter {
        Button {
          self.filter = nil
        } label: {
          Label(filter.rawValue, systemImage: "xmark.circle.fill")
        }
        .buttonStyle(.bordered)
        .accessibilityLabel("Clear filter, \(filter.rawValue)")
      }
    }
    .padding(.vertical, 4)
  }

  private var heading: some View {
    Text(byType ? "Types" : "Projects")
      .font(.system(.largeTitle, design: .serif, weight: .bold))
      .accessibilityAddTraits(.isHeader)
  }

  private var controls: some View {
    HStack(spacing: 8) {
      Button("Refresh", systemImage: "arrow.clockwise") {
        Task { await store.load() }
      }
      .disabled(store.loading)
      Button(
        "Filter",
        systemImage: filter == nil
          ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill"
      ) {
        searching = false
        showingFilter = true
      }
      if !store.local {
        Menu("More", systemImage: "ellipsis") {
          Button(
            "Disconnect", systemImage: "rectangle.portrait.and.arrow.right", action: store.signOut
          )
          .disabled(store.loading)
        }
      }
    }
    .buttonStyle(DirectoryControlStyle())
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    .controlSize(.large)
    .labelStyle(.iconOnly)
    .fixedSize()
  }

  private func summary(_ groups: [String: [Automation]]) -> some View {
    let count = Set(groups.values.joined().map(\.key)).count
    let unit =
      byType ? (groups.count == 1 ? "type" : "types") : (groups.count == 1 ? "project" : "projects")
    return VStack(alignment: .leading, spacing: 4) {
      Text("\(count) \(count == 1 ? "automation" : "automations") · \(groups.count) \(unit)")
        .foregroundStyle(.primary)
      if let message = store.message {
        Label(message, systemImage: "exclamationmark.triangle")
      } else if store.loading {
        Text("Refreshing…")
      } else if let time = store.updatedAt {
        Text("Updated \(time, format: .dateTime.hour().minute().second())")
      }
    }
    .font(.subheadline)
    .textCase(nil)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("inventory.status")
  }
}

private struct StatusFilter: View {
  @Environment(\.dismiss) private var dismiss
  let tasks: [Automation]
  @Binding var selection: ScheduleState?
  @State private var draft: ScheduleState?

  var body: some View {
    NavigationStack {
      List {
        option(nil, count: tasks.count)
        ForEach(ScheduleState.allCases, id: \.self) { status in
          option(status, count: tasks.count { $0.scheduleState == status })
        }
      }
      .navigationTitle("Filter by status")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Apply") {
            selection = draft
            dismiss()
          }
        }
      }
    }
    .onAppear { draft = selection }
    .presentationDetents([.medium, .large])
  }

  private func option(_ state: ScheduleState?, count: Int) -> some View {
    Button {
      draft = state
    } label: {
      HStack {
        Text(state?.rawValue ?? "All automations").foregroundStyle(.primary)
        Spacer()
        Text(count, format: .number).foregroundStyle(.secondary)
        if state == draft { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
      }
    }
    .accessibilityIdentifier("filter." + (state?.rawValue ?? "All"))
    .accessibilityAddTraits(state == draft ? .isSelected : [])
  }
}

private struct DirectoryControlStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(.tint)
      .frame(minWidth: 44, minHeight: 44)
      .contentShape(Circle())
      .glassEffect(.regular.interactive(), in: .circle)
      .opacity(configuration.isPressed ? 0.65 : 1)
  }
}
