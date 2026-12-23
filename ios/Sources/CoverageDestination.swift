#if DEBUG && targetEnvironment(simulator)
  import SwiftUI

  struct CoverageDestination: View {
    let entry: CoverageSample

    var body: some View {
      if let task = RunSamples.inventory.tasks.first(where: { $0.key == entry.id }) {
        AutomationDetail(task: task, zone: RunSamples.inventory.zone)
      } else if entry.canDraft {
        SampleRequestView(target: entry)
      } else {
        ContentUnavailableView(
          entry.status.rawValue,
          systemImage: entry.status == .excluded ? "minus.circle" : "questionmark.circle",
          description: Text(entry.id + "\n" + entry.reason)
        )
        .toolbar(.visible, for: .navigationBar)
      }
    }
  }

  struct SamplePrompt: View {
    let schedule: SampleSchedule

    var body: some View {
      LabeledContent("Declared authority", value: schedule.sampleAuthority)
      if let prompt = schedule.samplePrompt {
        DisclosureGroup("Review prompt") {
          Text(prompt).font(.subheadline).textSelection(.enabled)
        }
        .accessibilityIdentifier("prompt.review")
      } else {
        Text("Prompt unavailable in this sample.").foregroundStyle(.secondary)
      }
    }
  }

#endif
