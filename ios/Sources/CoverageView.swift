#if DEBUG && targetEnvironment(simulator)
  import SwiftUI

  struct CoverageLink: View {
    var project: String?

    var body: some View {
      if ProcessInfo.processInfo.arguments.contains(RunSamples.argument) {
        let entries = CoverageSample.all.filter { project == nil || $0.project == project }
        Section {
          NavigationLink {
            CoverageView(project: project, entries: entries)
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

  extension Array where Element == CoverageSample {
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
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var list = false
    @State private var selected: CoverageSample?
    let project: String?
    let entries: [CoverageSample]

    private var canCompare: Bool { project == nil && size <= .xLarge && !voiceOver }
    private var matrix: Bool { canCompare && !list }

    var body: some View {
      List {
        Section {
          VStack(alignment: .leading, spacing: 6) {
            Text(project.map { $0 + " coverage" } ?? "Coverage")
              .font(.system(.largeTitle, design: .serif, weight: .bold))
              .accessibilityAddTraits(.isHeader)
            Text("Sample · " + entries.coverageSummary).foregroundStyle(.secondary)
          }
          .padding(.horizontal, 8)
          .padding(.vertical, 6)
          .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
        }
        if matrix {
          Section("Core schedules") {
            CoverageMatrix { selected = $0 }
              .listRowInsets(EdgeInsets(top: 12, leading: 10, bottom: 12, trailing: 10))
          }
        }
        rows(.suggested, "Suggested by Codex")
        rows(.gap, "Review gaps")
        rows(.scheduled, matrix ? "Other schedules" : "Scheduled")
        rows(.excluded, "Excluded")
        rows(.unknown, "Unknown")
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

    private func rows(_ status: CoverageSample.Status, _ title: String) -> some View {
      let matches = entries.filter {
        $0.status == status
          && !(matrix && status == .scheduled && CoverageSample.core.contains($0.topic))
      }
      return Group {
        if !matches.isEmpty {
          Section(title) {
            ForEach(matches) { entry in
              NavigationLink {
                CoverageDestination(entry: entry)
              } label: {
                HStack(spacing: 12) {
                  CoverageMark(status: status).accessibilityHidden(true)
                  VStack(alignment: .leading, spacing: 4) {
                    Text(project == nil ? entry.id : entry.topic.rawValue).font(.headline)
                    Text(entry.reason).font(.subheadline).foregroundStyle(.secondary)
                  }
                }
                .padding(.vertical, 5)
              }
              .accessibilityIdentifier("coverage." + entry.id)
            }
          }
        }
      }
    }
  }

  private struct CoverageMatrix: View {
    let select: (CoverageSample) -> Void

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
          ForEach(CoverageSample.projects, id: \.self) { project in
            Divider().gridCellUnsizedAxes(.horizontal)
            GridRow {
              Text(project).font(.subheadline.weight(.medium)).fixedSize()
                .padding(.trailing, 5)
                .accessibilityHidden(true)
              ForEach(CoverageSample.core, id: \.self) { topic in
                cell(CoverageSample(project: project, topic: topic))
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

    private func cell(_ entry: CoverageSample) -> some View {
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
    let status: CoverageSample.Status

    private var style: (String, Color) {
      switch status {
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

  #Preview("Project comparison") {
    NavigationStack {
      CoverageView(project: nil, entries: CoverageSample.all)
    }
    .tint(.teal)
  }
#endif
