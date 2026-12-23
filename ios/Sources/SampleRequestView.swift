#if DEBUG && targetEnvironment(simulator)
  import SwiftUI

  struct SampleRequestView: View {
    @State private var selected: SampleSchedule?
    @State private var note = ""
    @State private var preview: SampleRequest?
    @FocusState private var editingNote: Bool
    let target: CoverageSample
    private let noteLimit = 240

    init(target: CoverageSample) {
      self.target = target
      _selected = State(initialValue: target.references.first)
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
      .navigationBarTitleDisplayMode(.inline)
      .toolbar(.visible, for: .navigationBar)
      .navigationDestination(item: $preview) { request in
        SampleReview(request: request)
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
              selected = selected ?? first
            }
          }
          choice("Start from scratch", active: selected == nil, id: "fresh") {
            selected = nil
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
      if note.count > noteLimit {
        let extra = note.count - noteLimit
        Label(
          extra == 1 ? "Remove 1 character to review" : "Remove \(extra) characters to review",
          systemImage: "exclamationmark.circle"
        )
        .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48)
        .accessibilityIdentifier("draft.overLimit")
      } else {
        Button {
          preview = SampleRequest(
            target: target, reference: selected,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines))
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

    private func referenceSection(_ reference: SampleSchedule) -> some View {
      Section("Reference schedule") {
        if target.references.count > 1 {
          Picker("Project", selection: $selected) {
            ForEach(target.references, id: \.key) { option in
              Text(option.project).tag(Optional(option))
            }
          }
          .accessibilityIdentifier("draft.reference")
        } else {
          LabeledContent("Project", value: reference.project)
        }
        LabeledContent("Schedule", value: reference.cadence)
        SamplePrompt(schedule: reference)
      }
    }

    private func sourceSection(_ run: RunReport) -> some View {
      Section("Suggested by this run") {
        VStack(alignment: .leading, spacing: 6) {
          Text(run.schedule.workflow).font(.headline)
          Text(run.timestamp + " MST").font(.caption).foregroundStyle(.secondary)
          Text(run.audit.evidence)
        }
        Label(
          "Possible overlap with the monthly review. Check whether a weekly report adds value.",
          systemImage: "square.on.square"
        )
        .font(.subheadline).foregroundStyle(.secondary)
        if let existing = CoverageSample.all.first(where: { $0.id == run.schedule.key }) {
          NavigationLink("Review existing schedule") {
            CoverageDestination(entry: existing)
          }
          .accessibilityIdentifier("draft.existing")
        }
      }
    }
  }

  private struct RequestHeading: View {
    let target: CoverageSample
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

  private struct SampleReview: View {
    let request: SampleRequest

    var body: some View {
      List {
        RequestHeading(
          target: request.target, title: "Review request", subtitle: request.target.topic.rawValue
        )
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 4, leading: 6, bottom: 4, trailing: 6))
        Section("Sample draft") {
          LabeledContent("Schedule", value: request.cadence)
            .accessibilityIdentifier("draft.timing")
          LabeledContent("Time zone", value: "Phoenix (MST)")
          LabeledContent("Authority", value: "Report only")
            .accessibilityIdentifier("draft.authority")
          LabeledContent("Based on", value: request.reference?.key ?? "New prompt")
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

  #Preview("Adapt a schedule") {
    NavigationStack {
      CoverageDestination(entry: CoverageSample(project: "Orchard", topic: .dependencies))
    }
    .tint(.teal)
  }
#endif
