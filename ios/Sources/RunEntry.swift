#if DEBUG && targetEnvironment(simulator)
  import SwiftUI

  struct RunEntry: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize
    @Binding var mailbox: RunMailbox
    let run: RunReport
    let openSchedule: () -> Void
    let openSuggestion: (CoverageSample) -> Void

    private var expanded: Bool { mailbox.expandedID == run.id }

    var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Button {
          withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            mailbox.toggleDetails(run.id)
          }
        } label: {
          RunSummary(run: run, showDay: mailbox.folder == .inbox && run.needsAttention)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("run." + run.id)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityHint(expanded ? "Hide run details" : "Show run details")
        .contextMenu {
          flag
          archive
          schedule
        }
        if expanded {
          audit
            .transition(.opacity)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      .swipeActions(edge: .leading) {
        flag.tint(.orange)
      }
      .swipeActions(edge: .trailing) {
        archive.tint(.teal)
      }
    }

    private var audit: some View {
      VStack(alignment: .leading, spacing: 10) {
        Divider()
        VStack(alignment: .leading, spacing: 10) {
          Text(run.audit.execution).font(.headline)
            .accessibilityAddTraits(.isHeader)
          Text(run.audit.action)
          detail("Evidence", run.audit.evidence)
          if let next = run.audit.next {
            detail("Next step", next)
          }
          if let proposal = run.audit.suggestion {
            detail("Suggested automation", proposal)
          }
          Text(run.timestamp + " MST").font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        if let suggestion = CoverageSample.suggestion(for: run) {
          Button {
            openSuggestion(suggestion)
          } label: {
            Label("Review suggestion", systemImage: "lightbulb").frame(minHeight: 44)
          }
          .accessibilityIdentifier("suggestion." + run.id)
        }
        schedule
        Divider()
        let layout =
          textSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
          : AnyLayout(HStackLayout(spacing: 12))
        layout {
          flag
          archive
        }
        .labelStyle(.titleAndIcon)
        .controlSize(.large)
        .buttonStyle(.bordered)
      }
      .font(.subheadline)
      .fixedSize(horizontal: false, vertical: true)
      .buttonStyle(.borderless)
      .padding(.vertical, 8)
    }

    private func detail(_ title: String, _ value: String) -> some View {
      VStack(alignment: .leading, spacing: 3) {
        Text(title).font(.subheadline.weight(.semibold))
        Text(value).foregroundStyle(.secondary)
      }
      .accessibilityElement(children: .combine)
    }

    private var schedule: some View {
      Button(action: openSchedule) {
        Label("View schedule", systemImage: "calendar")
          .frame(minHeight: 44)
          .contentShape(Rectangle())
      }
      .accessibilityIdentifier("schedule." + run.id)
    }

    private var flag: some View {
      Button(
        run.flagged ? "Unflag" : "Flag", systemImage: run.flagged ? "flag.slash" : "flag"
      ) { perform(.flag) }
      .accessibilityIdentifier("flag." + run.id)
    }

    private var archive: some View {
      Button(
        run.archived ? "Restore" : "Archive",
        systemImage: run.archived ? "arrow.uturn.backward" : "archivebox"
      ) { perform(.archive) }
      .accessibilityIdentifier("archive." + run.id)
    }

    private func perform(_ action: RunMailbox.Action) {
      withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
        mailbox.perform(action, on: run.id)
      }
      if let change = mailbox.lastChange {
        AccessibilityNotification.Announcement(change.message + ". Undo available.").post()
      }
    }
  }

  struct RunUndo: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var textSize
    @Binding var mailbox: RunMailbox
    let change: RunMailbox.Change

    var body: some View {
      let layout =
        textSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
        : AnyLayout(HStackLayout())
      layout {
        Text(change.message).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        controls
      }
      .padding(.leading, 16)
      .padding(.trailing, 8)
      .padding(.vertical, 5)
      .background(.regularMaterial, in: .rect(cornerRadius: 18))
      .padding(.horizontal)
      .task(id: change.id) {
        guard !voiceOver, !textSize.isAccessibilitySize else { return }
        try? await Task.sleep(for: .seconds(6))
        guard !Task.isCancelled, mailbox.lastChange?.id == change.id else { return }
        mailbox.lastChange = nil
      }
    }

    private var controls: some View {
      HStack {
        Spacer(minLength: 0)
        Button {
          mailbox.undo()
          AccessibilityNotification.Announcement("Change undone").post()
        } label: {
          Text("Undo").fontWeight(.semibold)
            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .layoutPriority(1)
        Button {
          mailbox.lastChange = nil
        } label: {
          Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel("Dismiss")
      }
    }
  }
#endif
