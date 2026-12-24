import SwiftUI

struct CoverageDestination: View {
  @Environment(BrowserStore.self) private var store
  let entry: CoverageItem
  @State private var note = ""
  @State private var showingNote = false

  var body: some View {
    let current = store.coverage.first { $0.id == entry.id }
    Group {
      if let current {
        destination(current)
      } else {
        ContentUnavailableView(
          "Coverage unavailable", systemImage: "questionmark.circle",
          description: Text("Refresh Runs and try again."))
      }
    }
    .toolbar(.visible, for: .navigationBar)
    .toolbar {
      if !note.isEmpty && current?.canDraft != true {
        Button("Draft note") { showingNote = true }
      }
    }
    .sheet(isPresented: $showingNote) {
      NavigationStack {
        ScrollView {
          Text(note).textSelection(.enabled).padding()
        }
        .navigationTitle("Draft note")
        .toolbar { Button("Done") { showingNote = false } }
      }
    }
  }

  @ViewBuilder private func destination(_ item: CoverageItem) -> some View {
    if item.canDraft {
      RequestDraftView(target: item, note: $note)
        .id(item.id)
        .toolbar {
          if item.status == .gap && !store.sample {
            Button("Reset scope") { store.setScope(item, to: .unknown) }
          }
        }
    } else if item.matches.count == 1, let task = store.task(item.schedule?.key) {
      AutomationDetail(task: task, zone: store.inventory?.zone)
    } else if !item.matches.isEmpty {
      List {
        Section("Multiple matches · check for duplicates") {
          ForEach(item.matches, id: \.key) { match in
            if let task = store.inventory?.tasks.first(where: { $0.key == match.key }) {
              NavigationLink {
                AutomationDetail(task: task, zone: store.inventory?.zone)
              } label: {
                VStack(alignment: .leading) {
                  Text(task.browsingName).font(.headline)
                  Text(task.status + " · " + task.schedule).font(.subheadline)
                }
              }
            }
          }
        }
      }
    } else if store.sample {
      ContentUnavailableView(
        item.status.rawValue, systemImage: "questionmark.circle",
        description: Text(item.label + "\n" + item.reason))
    } else {
      List {
        Section {
          Text(item.label).font(.system(.title, design: .serif, weight: .bold))
          Text(item.reason)
        }
        if !store.sample {
          Section {
            Button("Mark as needed and review") { store.setScope(item, to: .gap) }
            if item.status == .unknown {
              Button("Exclude this workflow") { store.setScope(item, to: .excluded) }
            } else {
              Button("Reset to unknown") { store.setScope(item, to: .unknown) }
            }
          } footer: {
            Text("Only for this session. No schedule will change.")
          }
        }
      }
      .navigationTitle(item.status.rawValue)
      .tint(.primary)
    }
  }
}

struct SchedulePrompt: View {
  @Environment(BrowserStore.self) private var store
  @State private var expanded = false
  @State private var instructions: String?
  @State private var unavailable = false
  let schedule: RunSchedule
  var reviewed: ((String?) -> Void)?

  var body: some View {
    #if DEBUG && targetEnvironment(simulator)
      if store.sample {
        LabeledContent("Declared authority", value: schedule.sampleAuthority)
        if let prompt = schedule.samplePrompt {
          DisclosureGroup("Review prompt") {
            Text(prompt).font(.subheadline).textSelection(.enabled)
          }.accessibilityIdentifier("prompt.review")
        } else {
          Text("Prompt unavailable in this sample.").foregroundStyle(.secondary)
        }
      } else {
        live
      }
    #else
      live
    #endif
  }

  private var live: some View {
    Group {
      LabeledContent("Declared authority", value: "Unknown")
      DisclosureGroup("Review prompt", isExpanded: $expanded) {
        if let instructions {
          Text(instructions).font(.subheadline).textSelection(.enabled)
        } else if unavailable {
          Text("Prompt unavailable. Close and reopen to retry.").foregroundStyle(.secondary)
        } else {
          ProgressView("Reading current instructions")
        }
      }
      .accessibilityIdentifier("prompt.review")
      .task(id: expanded) {
        guard expanded, instructions == nil else { return }
        unavailable = false
        reviewed?(nil)
        let text = await store.prompt(schedule.key)
        guard !Task.isCancelled else { return }
        instructions = text
        unavailable = text == nil
        reviewed?(text == nil ? nil : schedule.key)
      }
    }
  }
}
