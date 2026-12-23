#if DEBUG && targetEnvironment(simulator)
  import SwiftUI

  struct RunInbox: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize
    @Binding var mailbox: RunMailbox
    @State private var selectedSchedule: SampleSchedule?
    @State private var selectedSuggestion: CoverageSample?
    @State private var showingFilters = false
    @State private var days = Set<RunReport.Day>()
    @State private var digests = Set<RunReport.Day>()

    var body: some View {
      NavigationStack {
        ScrollViewReader { proxy in
          entries
            .onChange(of: mailbox.expandedID) { _, id in
              guard let id else { return }
              withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                proxy.scrollTo(id, anchor: textSize.isAccessibilitySize ? .top : .center)
              }
            }
        }
        .navigationTitle("Runs")
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $selectedSchedule) { schedule in
          let inventory = RunSamples.inventory
          if let task = inventory.tasks.first(where: { $0.key == schedule.key }) {
            AutomationDetail(task: task, zone: inventory.zone)
          } else {
            ContentUnavailableView(
              "Schedule unavailable", systemImage: "calendar.badge.exclamationmark")
          }
        }
        .navigationDestination(item: $selectedSuggestion) { suggestion in
          CoverageDestination(entry: suggestion)
        }
        .sheet(isPresented: $showingFilters) {
          RunFilterSheet(mailbox: $mailbox, draft: mailbox.filter)
        }
      }
    }

    private var entries: some View {
      List {
        Section {
          header
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        if mailbox.visible.isEmpty {
          empty
        }
        if !mailbox.attention.isEmpty {
          Section {
            ForEach(mailbox.attention) { run in row(run) }
          } header: {
            HStack {
              Text("Needs attention")
              Text(mailbox.attention.count, format: .number)
                .foregroundStyle(.orange)
                .padding(.horizontal, 7)
                .background(.orange.opacity(0.13), in: .capsule)
            }
            .foregroundStyle(.primary)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("runs.attention")
          }
        }
        ForEach(RunReport.Day.allCases, id: \.self) { day in
          let entries = mailbox.entries(on: day)
          if !entries.isEmpty { section(day, entries) }
        }
      }
      .listSectionSpacing(16)
      .safeAreaInset(edge: .bottom) {
        if let change = mailbox.lastChange {
          RunUndo(mailbox: $mailbox, change: change)
        }
      }
    }

    private var header: some View {
      VStack(alignment: .leading, spacing: 10) {
        HStack {
          Text("Runs")
            .font(.system(.largeTitle, design: .serif, weight: .bold))
            .accessibilityAddTraits(.isHeader)
          Spacer()
          Button("Filter runs", systemImage: "line.3.horizontal.decrease") {
            showingFilters = true
          }
          .buttonStyle(.glass)
          .buttonBorderShape(.circle)
          .controlSize(.large)
          .labelStyle(.iconOnly)
        }
        Text("Sample · Dec 22, 2026").font(.caption).foregroundStyle(.secondary)
        RunFolderPicker(selection: $mailbox.folder)
        if mailbox.filter != RunFilter() {
          Button {
            mailbox.filter = RunFilter()
          } label: {
            Label(mailbox.filter.label, systemImage: "xmark.circle.fill")
              .frame(minHeight: 44)
          }
          .buttonStyle(.borderless)
          .accessibilityLabel("Clear filters, \(mailbox.filter.label)")
          .accessibilityIdentifier("runs.clear")
        }
      }
      .padding(.vertical, 4)
    }

    private var empty: some View {
      let title =
        switch mailbox.folder {
        case .inbox: "You’re caught up"
        case .flagged: "No flagged runs"
        case .archive: "Archive is empty"
        }
      return ContentUnavailableView(
        mailbox.filter == RunFilter() ? title : "No matching runs", systemImage: "tray"
      )
      .listRowBackground(Color.clear)
    }

    private func section(_ day: RunReport.Day, _ entries: [RunReport]) -> some View {
      let routine = entries.filter { mailbox.folder == .inbox && $0.placement == .digest }
      let regular = entries.filter { mailbox.folder != .inbox || $0.placement != .digest }
      return Section {
        if day == .today || days.contains(day) {
          ForEach(regular) { run in row(run) }
          if !routine.isEmpty {
            digest(day, routine)
            if digests.contains(day) {
              ForEach(routine) { run in row(run) }
            }
          }
        }
      } header: {
        if day == .today {
          Text(day.rawValue)
        } else {
          disclosure(day, expanded: $days) {
            Text(day.rawValue)
            Text(runCount(entries.count)).foregroundStyle(.secondary)
          }
          .accessibilityIdentifier("day." + day.rawValue)
        }
      }
    }

    private func digest(_ day: RunReport.Day, _ entries: [RunReport]) -> some View {
      let count = Set(entries.map(\.schedule)).count
      let schedules = count == 1 ? "1 automation" : "\(count) automations"
      return disclosure(day, expanded: $digests) {
        Image(systemName: "square.stack.3d.up.fill")
          .foregroundStyle(.teal).frame(width: 32)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text("Daily digest").font(.headline)
          Text("\(runCount(entries.count)) · \(schedules)").font(.subheadline).foregroundStyle(
            .secondary)
        }
      }
      .listRowBackground(Color.teal.opacity(0.08))
      .accessibilityIdentifier("digest." + day.rawValue)
    }

    private func runCount(_ count: Int) -> String {
      count == 1 ? "1 run" : "\(count) runs"
    }

    private func disclosure(
      _ day: RunReport.Day, expanded: Binding<Set<RunReport.Day>>,
      @ViewBuilder label: () -> some View
    ) -> some View {
      let open = expanded.wrappedValue.contains(day)
      return Button {
        if open {
          expanded.wrappedValue.remove(day)
        } else {
          expanded.wrappedValue.insert(day)
        }
      } label: {
        HStack {
          label()
          Spacer(minLength: 4)
          Image(systemName: open ? "chevron.down" : "chevron.right")
            .font(.caption.bold()).foregroundStyle(.tertiary).accessibilityHidden(true)
        }
        .frame(minHeight: 44).contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityValue(open ? "Expanded" : "Collapsed")
    }

    private func row(_ run: RunReport) -> some View {
      RunEntry(mailbox: $mailbox, run: run) {
        selectedSchedule = run.schedule
      } openSuggestion: { suggestion in
        selectedSuggestion = suggestion
      }
      .id(run.id)
    }
  }

  #Preview("Sample inbox") {
    @Previewable @State var mailbox = RunMailbox(reports: RunSamples.reports)
    RunInbox(mailbox: $mailbox).tint(.teal)
  }
#endif
