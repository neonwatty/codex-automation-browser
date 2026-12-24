import SwiftUI

struct RequestDraftView: View {
  @Environment(BrowserStore.self) private var store
  @State private var reviewedKey: String?
  @State private var selectedKey: String?
  private var selected: RunSchedule? { target.references.first { $0.key == selectedKey } }
  @Binding private var note: String
  @State private var preview: RequestDraft?
  @FocusState private var editingNote: Bool
  let target: CoverageItem
  private let noteLimit = 240

  init(target: CoverageItem, note: Binding<String>) {
    _note = note
    self.target = target
    _selectedKey = State(initialValue: target.references.first?.key)
  }

  var body: some View {
    ScrollViewReader { proxy in
      form
        .onReceive(
          NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)
        ) { _ in
          if editingNote { proxy.scrollTo("note", anchor: .center) }
        }
    }
    .onChange(of: store.updatedAt) {
      reviewedKey = nil
      preview = nil
    }
    .navigationBarTitleDisplayMode(.inline)
    .toolbar(.visible, for: .navigationBar)
    .navigationDestination(item: $preview) { request in
      DraftReview(request: request)
    }
  }

  private var form: some View {
    List {
      Section {
        RequestHeading(
          target: target, title: target.topic.rawValue, subtitle: target.status.rawValue)
        Text(target.reason).font(.subheadline)
      }
      .listRowBackground(Color.clear)
      .listRowSeparator(.hidden)
      .listRowInsets(EdgeInsets(top: 4, leading: 6, bottom: 4, trailing: 6))
      if let source = target.source {
        sourceSection(source)
      }
      Section("Draft one automation") {
        if let first = target.references.first {
          choice("Adapt an existing schedule", active: selected != nil, id: "adapt") {
            selectedKey = selected?.key ?? first.key
          }
        }
        choice("Start from scratch", active: selected == nil, id: "fresh") {
          selectedKey = nil
        }
      }
      if let reference = selected {
        referenceSection(reference)
      }
      noteSection
    }
    .safeAreaInset(edge: .bottom) {
      reviewControl
        .padding(.horizontal).padding(.vertical, 6)
        .background(.regularMaterial)
    }
    .listSectionSpacing(16)
    .scrollDismissesKeyboard(.interactively)
  }

  @ViewBuilder private var reviewControl: some View {
    if let selected, !store.sample, reviewedKey != selected.key {
      Text("Open the reference prompt to review it, or start from scratch.").font(.subheadline)
    } else if note.count > noteLimit {
      let extra = note.count - noteLimit
      Label(
        extra == 1 ? "Remove 1 character to review" : "Remove \(extra) characters to review",
        systemImage: "exclamationmark.circle"
      )
      .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48)
      .accessibilityIdentifier("draft.overLimit")
    } else {
      Button {
        preview = RequestDraft(
          target: target, reference: selected,
          note: note.trimmingCharacters(in: .whitespacesAndNewlines), zone: store.inventory?.zone)
      } label: {
        Text("Review request").font(.headline).frame(maxWidth: .infinity)
      }
      .buttonStyle(.borderedProminent).controlSize(.large)
      .tint(Color(red: 0.02, green: 0.42, blue: 0.44))
      .accessibilityIdentifier("draft.review")
    }
  }

  private var noteSection: some View {
    Section {
      TextField("Optional note", text: $note, axis: .vertical)
        .lineLimit(2...4)
        .focused($editingNote)
        .id("note")
        .accessibilityIdentifier("draft.note")
    } footer: {
      Text("Up to \(noteLimit) characters. Drafts are report only. Permissions never carry over.")
    }
  }

  private func choice(
    _ name: String, active: Bool, id: String, select: @escaping () -> Void
  ) -> some View {
    Button(action: select) {
      HStack(spacing: 12) {
        Image(systemName: active ? "checkmark.circle.fill" : "circle")
          .foregroundStyle(active ? Color.teal : .secondary)
        VStack(alignment: .leading, spacing: 3) {
          Text(name).foregroundStyle(.primary)
          if active {
            let timing = selected.map { $0.project + " · " + $0.cadence } ?? target.topic.timing
            Text(timing).font(.subheadline).foregroundStyle(.secondary)
          }
        }
      }
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("draft." + id)
    .accessibilityAddTraits(active ? .isSelected : [])
  }

  private func referenceSection(_ reference: RunSchedule) -> some View {
    Section("Reference schedule") {
      if target.references.count > 1 {
        Picker("Project", selection: $selectedKey) {
          ForEach(target.references, id: \.key) { option in
            Text(store.sample ? option.project : option.label).tag(Optional(option.key))
          }
        }
        .accessibilityIdentifier("draft.reference")
      } else {
        LabeledContent("Project", value: reference.project)
      }
      LabeledContent("Schedule", value: reference.cadence)
      if !store.sample {
        LabeledContent("Reference next run", value: reference.next)
        Text("Use its timing and workflow as a guide. The draft uses a report-only template.")
          .font(.caption).foregroundStyle(.secondary)
      }
      SchedulePrompt(schedule: reference) { reviewedKey = $0 }.id(reference.key).id(store.updatedAt)
    }
  }

  private func sourceSection(_ run: RunReport) -> some View {
    Section("Suggested by this run") {
      VStack(alignment: .leading, spacing: 6) {
        Text(run.schedule.workflow).font(.headline)
        Text(run.timestamp + " " + store.runZone).font(.caption).foregroundStyle(
          .secondary)
        Text(run.audit.evidence)
      }
      Label(
        "Possible overlap. Compare the proposed work with existing schedules.",
        systemImage: "square.on.square"
      )
      .font(.subheadline).foregroundStyle(.secondary)
      let matches = target.matches.isEmpty ? [run.schedule] : target.matches
      ForEach(matches, id: \.key) { schedule in
        if let task = store.inventory?.tasks.first(where: { $0.key == schedule.key }) {
          NavigationLink(matches.count == 1 ? "Review existing schedule" : schedule.label) {
            AutomationDetail(task: task, zone: store.inventory?.zone)
          }.accessibilityIdentifier("draft.existing")
        }
      }
    }
  }
}

private struct RequestHeading: View {
  let target: CoverageItem
  let title: String
  let subtitle: String

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label(target.project + " · " + subtitle, systemImage: "folder")
        .font(.subheadline).foregroundStyle(.secondary)
      Text(title).font(.system(.title, design: .serif, weight: .bold))
        .accessibilityAddTraits(.isHeader)
    }
  }
}

private struct DraftReview: View {
  @Environment(BrowserStore.self) private var store
  let request: RequestDraft

  var body: some View {
    List {
      RequestHeading(
        target: request.target, title: "Review request", subtitle: request.target.topic.rawValue
      )
      .listRowBackground(Color.clear)
      .listRowSeparator(.hidden)
      .listRowInsets(EdgeInsets(top: 4, leading: 6, bottom: 4, trailing: 6))
      Section(store.sample ? "Sample draft" : "Draft") {
        LabeledContent("Schedule", value: request.cadence)
          .accessibilityIdentifier("draft.timing")
        LabeledContent("Time zone", value: request.zone ?? "Unknown")
        LabeledContent("Authority", value: "Report only")
          .accessibilityIdentifier("draft.authority")
        LabeledContent("Based on", value: request.reference?.label ?? "New prompt")
          .accessibilityIdentifier("draft.basis")
        if let source = request.target.source {
          LabeledContent(
            "Suggested by", value: source.schedule.workflow + " · " + source.timestamp)
        }
      }
      Section("Proposed prompt") {
        Text(request.prompt).textSelection(.enabled)
          .accessibilityIdentifier("draft.prompt")
      }
      if !request.note.isEmpty {
        Section("Your note") { Text(request.note).accessibilityIdentifier("draft.reviewedNote") }
      }
      Label("Preview only. Nothing will be sent to Codex.", systemImage: "lock")
        .font(.subheadline).foregroundStyle(.secondary).listRowBackground(Color.clear)
    }
    .listSectionSpacing(16)
    .navigationBarTitleDisplayMode(.inline)
  }
}
