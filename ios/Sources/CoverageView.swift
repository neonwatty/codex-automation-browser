import SwiftUI

struct CoverageLink: View {
  @Environment(BrowserStore.self) private var store
  var project: String?

  var body: some View {
    let entries = store.coverage.filter { project == nil || $0.project == project }
    if store.showsReports && !entries.isEmpty {
      Section {
        NavigationLink {
          CoverageView(project: project)
        } label: {
          HStack(spacing: 12) {
            Image(systemName: "square.grid.3x3.fill")
              .foregroundStyle(.teal)
              .frame(width: 38, height: 38)
              .background(.teal.opacity(0.13), in: .rect(cornerRadius: 11))
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
              Text("Coverage").font(.headline)
              Text((project == nil ? "All types · " : "") + entries.coverageSummary)
                .font(.subheadline).foregroundStyle(.secondary)
            }
          }
          .padding(.vertical, 5)
        }
        .accessibilityIdentifier("coverage.open")
      }
    }
  }
}

extension Array where Element == CoverageItem {
  fileprivate var coverageSummary: String {
    let gaps = count { $0.status == .gap }

    let suggestions = count { $0.status == .suggested }
    return [
      gaps == 1 ? "1 gap" : "\(gaps) gaps",

      suggestions == 1 ? "1 suggestion" : suggestions > 1 ? "\(suggestions) suggestions" : nil,
    ].compactMap { $0 }.joined(separator: " · ")
  }
}

struct CoverageView: View {
  @Environment(BrowserStore.self) private var store
  @Environment(\.dynamicTypeSize) private var size
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @State private var list = false
  @State private var selected: CoverageItem?
  let project: String?
  private var entries: [CoverageItem] {
    store.coverage.filter { project == nil || $0.project == project }
  }

  private var canCompare: Bool { project == nil && size <= .xLarge && !voiceOver }
  private var matrix: Bool { canCompare && !list }

  var body: some View {
    List {
      Section {
        VStack(alignment: .leading, spacing: 6) {
          Text(project.map { $0 + " coverage" } ?? "Coverage")
            .font(.system(.largeTitle, design: .serif, weight: .bold))
            .accessibilityAddTraits(.isHeader)
          Text((store.sample ? "Sample · " : "") + entries.coverageSummary).foregroundStyle(
            .secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
      }
      if matrix {
        Section("Core schedules") {
          CoverageMatrix(entries: entries) { selected = $0 }
            .listRowInsets(EdgeInsets(top: 12, leading: 10, bottom: 12, trailing: 10))
        }
      }
      rows(.suggested, "Suggested by Codex")
      rows(.gap, "Review gaps")
      rows(.scheduled, matrix ? "Other schedules" : "Scheduled")
      rows(.inactive, "Paused or missing a next run")
      rows(.excluded, "Excluded")
      rows(.unknown, store.sample ? "Unknown" : "Unknown · Review scope")
    }
    .listSectionSpacing(16)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar(.visible, for: .navigationBar)
    .toolbar {
      if canCompare {
        ToolbarItem(placement: .topBarTrailing) {
          Button(
            list ? "Show matrix" : "Show list",
            systemImage: list ? "square.grid.3x3" : "list.bullet"
          ) {
            list.toggle()
          }
          .accessibilityIdentifier("coverage.layout")
        }
      }
    }
    .navigationDestination(item: $selected) { entry in
      CoverageDestination(entry: entry)
    }
  }

  private func rows(_ status: CoverageItem.Status, _ title: String) -> some View {
    let matches = entries.filter {
      $0.status == status
        && !(matrix && status == .scheduled && CoverageItem.core.contains($0.topic))
    }
    return Group {
      if !matches.isEmpty {
        Section(title) {
          ForEach(matches) { entry in
            Button {
              selected = entry
            } label: {
              HStack(spacing: 12) {
                CoverageMark(status: status).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                  Text(project == nil ? entry.label : entry.topic.rawValue).font(.headline)
                  Text(entry.reason).font(.subheadline).foregroundStyle(.secondary)
                }
              }
              .padding(.vertical, 5)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coverage." + entry.id)
          }
        }
      }
    }
  }
}

private struct CoverageMatrix: View {
  let entries: [CoverageItem]
  let select: (CoverageItem) -> Void

  var body: some View {
    VStack(spacing: 0) {
      Grid(horizontalSpacing: 0, verticalSpacing: 2) {
        GridRow {
          Text("Project").gridColumnAlignment(.leading)
          ForEach(["Issues", "Code", "Deps", "Growth"], id: \.self) { label in
            Text(label).fixedSize().padding(.horizontal, 2)
          }
        }
        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
        .padding(.bottom, 5)
        .accessibilityHidden(true)
        let projects = Set(entries.filter { $0.topic == .issues }.map(\.project))
        ForEach(projects.sorted(), id: \.self) { project in
          Divider().gridCellUnsizedAxes(.horizontal)
          GridRow {
            Text(project).font(.subheadline.weight(.medium)).fixedSize(
              horizontal: false, vertical: true
            )
            .padding(.trailing, 5)
            .accessibilityHidden(true)
            ForEach(CoverageItem.core, id: \.self) { topic in
              if let item = entries.first(where: { $0.project == project && $0.topic == topic }) {
                cell(item)
              }
            }
          }
        }
      }
      Divider()
      Grid(alignment: .leading, horizontalSpacing: 32, verticalSpacing: 8) {
        GridRow {
          Label("Scheduled", systemImage: "checkmark.circle.fill")
          Label("Gap", systemImage: "plus.circle")
        }
        GridRow {
          Label("Excluded", systemImage: "minus")
          Label("Unknown", systemImage: "questionmark")
        }
      }
      .font(.caption).foregroundStyle(.secondary).padding(.top, 10)
    }
  }

  private func cell(_ entry: CoverageItem) -> some View {
    Button {
      select(entry)
    } label: {
      CoverageMark(status: entry.status)
        .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(entry.id + ", " + entry.status.rawValue)
    .accessibilityIdentifier("matrix." + entry.id)
  }
}

private struct CoverageMark: View {
  let status: CoverageItem.Status

  private var style: (String, Color) {
    switch status {
    case .inactive: ("pause.circle", .orange)
    case .scheduled: ("checkmark.circle.fill", .teal)
    case .suggested: ("lightbulb.fill", .purple)
    case .gap: ("plus.circle", .orange)
    case .excluded: ("minus", .secondary)
    case .unknown: ("questionmark", .secondary)
    }
  }

  var body: some View {
    Image(systemName: style.0)
      .font(.body.weight(.semibold))
      .foregroundStyle(style.1)
      .frame(width: 32, height: 32)
      .background(style.1.opacity(status == .gap || status == .suggested ? 0.12 : 0), in: .circle)
  }
}
